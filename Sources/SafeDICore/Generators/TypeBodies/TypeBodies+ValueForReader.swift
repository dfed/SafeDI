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

	/// Whether the mock of this root, which hands a type a value when it enters `loop` there, hands the type the value in every
	/// later round too, as 2.4.6 does. The mock of a type in the loop doesn't, nor does a public mock, but for one that enters
	/// the loop through the loop's own property (`loopsEnteredThroughOwnProperty`).
	func handsValueInEveryRound(ofLoop loop: Int) -> Bool {
		!isPublicMock && !loopsOfMockedType.contains(loop)
	}

	/// Whether the mock of this root hides `value`, which only an override gives, from the type that reads it.
	func hidesFromReader(_ value: ReadValue) -> Bool {
		if isPublicMock {
			value.isHiddenFromReaderInPublicMocks && value.loopEnteredThroughOwnProperty.map(loopsEnteredThroughOwnProperty.contains) != true
		} else if let loop = value.loopEnteredFromOutside {
			!handsValueInEveryRound(ofLoop: loop)
		} else {
			value.isHiddenFromReaderInOtherMocks
		}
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
/// decides it is here: the order in which a read tries the values a body binds (`valuesInOrder`), and which reads made only
/// if available get `nil` because a type that builds their reader needs the label in another form (`answersWithoutValue()`,
/// `rowsLeftToOverrides(ofBody:handedInLoopsAmong:through:rowsHandedThroughEntries:rowsRead:rowsCapturedByBuilders:optionalRowsByBody:)`).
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
	/// A value that only an override gives (`TypeBody.ReadValue.isGivenOnlyByOverride`) finds the overrides alone, and
	/// nothing where the type that reads it hides it (`TypeBody.hidesFromReader(_:)`). A type
	/// between the root and the one that hands the value on declares no value of the label that gives it: that one needs the
	/// label from above in another form, which such a declaration would hide, and SafeDI reports that before it writes code.
	func valuesInOrder(_ bindings: [Binding], for value: TypeBody.ReadValue, at spot: Int32, in body: TypeBody) -> [Binding] {
		var bindings = bindings
		if value.isGivenOnlyByOverride || value.passesUnprovided {
			let isRenamedPastOwnOptional = value.passesUnprovided && value.isRenamedAsOptional && bindings.contains { origin(of: $0, in: body) == .declaredByTypeBesideOverride }
			bindings = body.isRoot && !body.hidesFromReader(value) && !isRenamedPastOwnOptional ? bindings.filter { binding in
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
			case .declaredByType: 1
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

	/// The instances of a lazy wrapper to hand to the types that a mock’s root builds and that read it only if available, where a
	/// type beneath the mocked type requires the wrapper as an optional, so that the mock makes it. An app gives such a reader
	/// `nil`, since a wrapper that may be `nil` gives no instance, and so does the mock, until a test sets what the wrapper
	/// makes (`ReadForm.isOnlyWhereSet`). A label that the mocked type declares itself is that value. `WaysOfSetInstances` says
	/// which readers then get it.
	///
	/// A `@Sendable` function and an `actor` get `nil` all the same: SafeDI doesn’t know whether the instance is `Sendable`, and
	/// Swift refuses both for one that isn’t. A wrapper that a public mock is passed gives its instance to no reader, as in an app that
	/// forwards one: only what `safeDIOverrides` holds counts as set.
	///
	/// The work grows with what the roots of such mocks hand, and once per module with what the calls beneath hand on. A module
	/// without such a mock has its roots’ items looked at once.
	func instancesThatTestsSet() -> [(root: Int, call: Int, row: Int, item: Int32)] {
		var instances = [(root: Int, item: Int32, property: Property)]()
		for root in roots {
			let body = bodies[root]
			for (index, item) in body.items.enumerated() where item.origin == .madeForTypesBeneath && item.property.typeDescription.isOptional {
				guard case let .built(built, _, _) = item.kind, let instanceType = item.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType, !body.scope.instantiable.dependencies.contains(where: { $0.property.label == item.property.label }) else { continue }
				switch bodies[Int(built)].mockConstruction.override {
				case .closure, .configuration, .closureInPlaceOfCall:
					instances.append((root, Int32(index), Property(label: item.property.label, typeDescription: instanceType)))
				case .none, .overridesOfCalledMock:
					break
				}
			}
		}
		guard !instances.isEmpty else { return [] }
		var steps = instances.count
		defer { GenerationWork.record(steps, by: .answeringReadsFromAbove) }
		let rowsTaken = rowsTakenBySendableFunctionsAndActors(steps: &steps)
		let ways = WaysOfSetInstances(to: Set(instances.map(\.property)), in: self, steps: &steps)
		var handed = [(root: Int, call: Int, row: Int, item: Int32)]()
		for (root, item, instance) in instances {
			for (index, call) in bodies[root].calls.enumerated() where item < call.spot {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					// What the root binds nothing for is a row of its own that no caller answers.
					guard case .row = answer else { continue }
					let held = bodies[Int(call.body)].rows[row]
					let value = values[Int(held.value)]
					guard value.property == instance, !held.isRequired, !value.isGivenOnlyByOverride, !value.passesUnprovided, !value.isUnprovidedInSendableFunction, !value.isTakenForItself, !rowsTaken.contains(RowOfBody(body: Int(call.body), row: row)), ways.hands(instance, at: call, of: root, to: row, in: self) else { continue }
					handed.append((root, index, row, item))
				}
			}
		}
		return handed
	}

	/// What a mock makes for a type that requires it and also offers an override of, since another type declares a value of the
	/// label that nothing in the module builds: for each type that receives the value only if available, not beneath such a
	/// declaration, the call of the root that hands it and the item that makes it. An app gives such a type the value made, so
	/// the mock does wherever no test sets the override. A type that needs the label in another form, itself or beneath it,
	/// keeps the override alone. So does a type that receives the value in a lazy wrapper: a value made in that wrapper is of
	/// the same property and answers the type by itself, and an app gives it nothing of a value made in the other wrapper.
	///
	/// The work grows with the items of the roots whose mocks offer such an override and with what their calls hand, and once with the
	/// rows and reads of each body that such a root calls.
	func valuesMadeBehindOverrides() -> [(root: Int, call: Int, row: Int, item: Int32, override: Int32)] {
		var steps = 0
		defer { GenerationWork.record(steps, by: .answeringReadsFromAbove) }
		var handed = [(root: Int, call: Int, row: Int, item: Int32, override: Int32)]()
		var optionalRowsByBody = [Int32: [OptionalRow]]()
		for root in roots where bodies[root].offersOverridesOfOnlyIfAvailable {
			let body = bodies[root]
			steps += body.items.count
			var itemsByValue = [Property: Int32]()
			for (index, item) in body.items.enumerated() where item.origin == .madeForTypesBeneath && !item.property.typeDescription.isOptional && itemsByValue[item.property.instanceOrValue] == nil {
				itemsByValue[item.property.instanceOrValue] = Int32(index)
			}
			guard !itemsByValue.isEmpty else { continue }
			let neededByType = neededFromAbove(by: body)
			for (index, call) in body.calls.enumerated() {
				steps += call.answers.count
				guard call.answers.contains(where: { body.origin(of: $0) == .overrideOfOnlyIfAvailable }) else { continue }
				if optionalRowsByBody[call.body] == nil {
					optionalRowsByBody[call.body] = optionalRows(of: bodies[Int(call.body)])
				}
				for optionalRow in optionalRowsByBody[call.body, default: []] where !optionalRow.isHiddenByAnyType && body.origin(of: call.answers[optionalRow.row]) == .overrideOfOnlyIfAvailable {
					let row = bodies[Int(call.body)].rows[optionalRow.row]
					let value = values[Int(row.value)]
					guard !isUnprovided(row), !value.isGivenOnlyByOverride, value.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil, !Self.isHidden(value, by: neededByType), let item = itemsByValue[value.property.instanceOrValue], item < call.spot, case let .forwarded(override) = call.answers[optionalRow.row] else { continue }
					handed.append((root, index, optionalRow.row, item, override))
				}
			}
		}
		return handed
	}

	/// The rows whose value a `@Sendable` function or an `actor` takes, in the body or beneath it. Each row is visited once, from
	/// the calls of its body.
	///
	/// What a `@Sendable` function of a mock builds is a body of its own that is `Sendable`, whether an item, a loop’s member or a
	/// level inside a place’s closure forms it, so the bodies tell all of them. The closures that take what a library’s type is
	/// handed stand only in production’s calls (`ConstructionScope.seamCall`): a mock builds that type itself.
	private func rowsTakenBySendableFunctionsAndActors(steps: inout Int) -> Set<RowOfBody> {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var rowsTaken = Set<RowOfBody>()
		for (index, body) in bodies.enumerated() {
			steps += body.rows.count + body.calls.count
			if body.isSendable || body.scope.instantiable.declarationType == .actorType {
				rowsTaken.formUnion(body.rows.indices.map { RowOfBody(body: index, row: $0) })
			}
			for (position, call) in body.calls.enumerated() {
				callers[Int(call.body)].append((index, position))
			}
		}
		var pending = Array(rowsTaken)
		while let row = pending.popLast() {
			steps += callers[row.body].count
			for (caller, call) in callers[row.body] {
				guard case let .row(above) = bodies[caller].calls[call].answers[row.row] else { continue }
				let rowAbove = RowOfBody(body: caller, row: Int(above))
				if rowsTaken.insert(rowAbove).inserted {
					pending.append(rowAbove)
				}
			}
		}
		return rowsTaken
	}

	/// The answers that a type gets `nil` in place of, for what it, or a type beneath it, reads only if available, where the app
	/// that builds it could not give the value: the nearest declaration above gives a label in one form only, while a mock
	/// root holds every form its types ask for.
	///
	/// What a test sets reaches every reader beneath, until a type between builds the label itself or forwards it, or a test
	/// sets a nearer value. Past a type that builds the label only if available, `leaveOutOverridesOfDeclaredValues()` decides.
	/// The one exception is a type that requires the label from above in another form: it decides that form for all it builds,
	/// also where a test sets an override, but for three values. One is what the type declares itself under the label, as a
	/// rename that keeps its label does: that declaration is the nearest to what the type builds. Another is an override that
	/// the type hands on around a loop (`TypeBody.ReadValue.isGivenOnlyByOverride`), which reaches its reader in every round.
	/// The third is what the mock makes itself for the types beneath, where a type that the mocked type builds reads it in the
	/// form that the mock makes and under its own label. A type that only renames the value gets `nil`, as in 2.4.6. The
	/// instance of a lazy wrapper that the mock makes is handed only where a test sets it (`instancesThatTestsSet()`).
	///
	/// Where only a type beneath the reader needs the other form, the reader gets `nil` too, also where a test sets an
	/// override, as in 2.4.6. A type that instantiates the value itself, where nothing in the module provides it, reads no
	/// declaration above, so it needs no form from there and gets none taken away.
	///
	/// Nothing around a call of another module's public mock hides a value from what fills the mock's places, nor does what
	/// fills them hide one from the mock or from the types it builds.
	///
	/// A type that a `Sendable` builder of the label itself makes gets nothing that the mock makes, takes or offers as an
	/// override under that label for other types, for itself or a type beneath it, where any of them needs the label in
	/// another form, as in 2.4.6: SafeDI doesn’t know whether that value is `Sendable`, and a `@Sendable` function that
	/// captures one that isn’t doesn’t compile. An override reaches this type all the same where another `@Sendable` function
	/// of the mock captures it (`valuesCaptured(by:)`), since it has to be `Sendable` anyway, and where 2.4.6 hands it over
	/// (`overridesHandedLikeTypesBuiltAlike(_:handingsByRow:)`).
	///
	/// What a type declares itself hides the label from all it builds too. An app that gives a value above such a type in a form
	/// that the declaration doesn’t is refused, so a reader of that form gets `nil` in every app.
	///
	/// What a type itself needs hides the label from all it builds. What only a type beneath it needs hides it from the type
	/// alone, not from another type beneath: a row that such a type reads through is one of `rowsReadBeneath`, by body, and
	/// `rowsHidden` are the rows that get no value from it.
	///
	/// The work grows with the dependencies and rows of the bodies and what each call hands.
	func answersWithoutValue() -> (answers: [(body: Int, call: Int, row: Int, isForAllBeneath: Bool)], rowsReadBeneath: [Int: [Int]], rowsHidden: Set<RowOfBody>) {
		guard readsOnlyIfAvailable else { return ([], [:], []) }
		var steps = 0
		var rowsLeftOutForType = [RowOfBody]()
		var answers = [(body: Int, call: Int, row: Int, isForAllBeneath: Bool)]()
		var overridesOfOwnBuilder = [OverrideOfOwnBuilder]()
		let optionalRowsByBody = bodies.map(optionalRows(of:))
		for index in bodies.indices {
			let body = bodies[index]
			steps += body.calls.count
			guard body.calls.contains(where: { !optionalRowsByBody[Int($0.body)].isEmpty }) else { continue }
			let dependencies = body.scope.instantiable.dependencies
			let neededByType = neededFromAbove(by: body)
			let declaredByType = [String: [Property]](grouping: dependencies.lazy.filter { !$0.source.isReceived }.map(\.property), by: \.label)
			steps += 2 * dependencies.count
			for (call, called) in body.calls.enumerated() {
				let isInstantiatedByType = body.isInstantiatedByType(atSpot: called.spot)
				for optionalRow in optionalRowsByBody[Int(called.body)] {
					let (row, isHiddenByCalledBody, isReceivedByCalledType) = (optionalRow.row, optionalRow.isHidden, optionalRow.isReceivedByType)
					let read = values[Int(bodies[Int(called.body)].rows[row].value)]
					guard !read.passesUnprovided else { continue }
					let isCaptured = isCapturedNonSendableWrapper(read, readBy: bodies[Int(called.body)])
					guard isCaptured || bodies[Int(called.body)].rows[row].readers.contains(.receivingOutsideFills) else { continue }
					let answer = called.answers[row]
					let origin = body.origin(of: answer)
					let isMadeInFormRead = switch answer {
					case let .item(index), let .made(index):
						origin == .madeForTypesBeneath && body.items[Int(index)].property.asUnwrappedProperty == read.property
					case .forwarded, .row, .field, .handed, .level, .nothing, .notBoundYet:
						false
					}
					let isHiddenByDeclaration = isInstantiatedByType
						&& origin?.isNearerThanReadsOfType != true
						&& Self.isHidden(read, byDeclarations: declaredByType)
					let isHiddenByType = isInstantiatedByType
						&& origin?.isNearerThanReadsOfType != true
						&& !(isMadeInFormRead && isReceivedByCalledType)
						&& !isGivenOnlyByOverride(answer, in: body)
						&& Self.isHidden(read, by: neededByType)
					let isHiddenBeneath = switch answer {
					case .item, .made:
						body.isRoot && !(isMadeInFormRead && isReceivedByCalledType)
					case .forwarded:
						body.isRoot
					case let .row(above):
						// What another type beneath the caller needs is no override.
						isCaptured || body.rows[Int(above)].isRequired
					case .field, .handed, .level, .nothing, .notBoundYet:
						false
					}
					let isHiddenInSendableFunction = origin?.isNearerThanReadsOfType == false
						&& bodies[Int(called.body)].isSendable
						&& body.items[Int(called.spot)].property.label == read.property.label
						&& !read.property.propertyType.isSendable
						&& optionalRow.isHiddenByAnyType
					if isHiddenByDeclaration || isHiddenByType || isHiddenInSendableFunction && origin != .overrideOfOnlyIfAvailable {
						answers.append((index, call, row, true))
					} else if isHiddenInSendableFunction {
						overridesOfOwnBuilder.append(OverrideOfOwnBuilder(body: index, call: call, row: row, isHiddenFromCalledType: isHiddenByCalledBody && isHiddenBeneath))
					} else if isHiddenByCalledBody, isHiddenBeneath {
						answers.append((index, call, row, false))
						rowsLeftOutForType.append(RowOfBody(body: Int(called.body), row: row))
					}
				}
				steps += optionalRowsByBody[Int(called.body)].count
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		let handingsByRow = overridesOfOwnBuilder.isEmpty ? [:] : handingsByRow(besides: overridesOfOwnBuilder, leftOut: answers)
		let valuesCaptured = overridesOfOwnBuilder.isEmpty ? [:] : valuesCaptured(by: handingsByRow)
		let overridesHandedLikeTypesBuiltAlike = overridesHandedLikeTypesBuiltAlike(overridesOfOwnBuilder, handingsByRow: handingsByRow)
		for (position, handed) in overridesOfOwnBuilder.enumerated() {
			let called = bodies[handed.body].calls[handed.call]
			// 2.4.6 writes a reader that two types build alike once for both, except in a public mock.
			let isHandedLikeTypesBuiltAlike = overridesHandedLikeTypesBuiltAlike.contains(position) && !bodies[handed.body].isPublicMock
			if !valuesCaptured[handed.body, default: []].contains(called.answers[handed.row]), !isHandedLikeTypesBuiltAlike {
				answers.append((handed.body, handed.call, handed.row, true))
			} else if handed.isHiddenFromCalledType {
				answers.append((handed.body, handed.call, handed.row, false))
				rowsLeftOutForType.append(RowOfBody(body: Int(called.body), row: handed.row))
			}
		}
		guard !rowsLeftOutForType.isEmpty else { return (answers, [:], []) }
		let rowsHidden = rowsHidden(optionalRowsByBody: optionalRowsByBody)
		return (answers, rowsReadBeneath(rowsLeftOutForType, rowsHidden: rowsHidden), rowsHidden)
	}

	/// An override that a call by a `Sendable` builder of the override’s own label hands.
	private struct OverrideOfOwnBuilder {
		let body: Int
		let call: Int
		let row: Int
		/// Whether the called type gets no such override for itself, whichever builder makes it.
		let isHiddenFromCalledType: Bool
	}

	/// By row: what the calls of its body answer it with, without `overrides`, what `leftOut` holds, and the values that a call
	/// in a loop hides (`TypeBody.Call.valuesHidden`). The work grows with what the calls hand.
	private func handingsByRow(besides overrides: [OverrideOfOwnBuilder], leftOut: [(body: Int, call: Int, row: Int, isForAllBeneath: Bool)]) -> [RowOfBody: [HandingOfRow]] {
		var rowsLeftOutByCall = [CallOfBody: [Int: Bool]]()
		for override in overrides {
			rowsLeftOutByCall[CallOfBody(body: override.body, call: override.call), default: [:]][override.row] = true
		}
		for answer in leftOut {
			rowsLeftOutByCall[CallOfBody(body: answer.body, call: answer.call), default: [:]][answer.row] = answer.isForAllBeneath
		}
		var handingsByRow = [RowOfBody: [HandingOfRow]]()
		var steps = 0
		for (index, body) in bodies.enumerated() {
			for (call, called) in body.calls.enumerated() {
				steps += called.answers.count
				let rowsLeftOut = rowsLeftOutByCall[CallOfBody(body: index, call: call), default: [:]]
				let valuesHidden = Set(called.valuesHidden.map { numbersOfValuesKept[Int($0)].value })
				let rows = bodies[Int(called.body)].rows
				for (row, answer) in called.answers.enumerated() where rowsLeftOut[row] != true && !(rows[row].isEnteredWithLoop && valuesHidden.contains(rows[row].value)) {
					handingsByRow[RowOfBody(body: Int(called.body), row: row), default: []].append(HandingOfRow(caller: index, answer: answer, property: body.items[Int(called.spot)].property, isForTypesBeneath: rowsLeftOut[row] == false))
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return handingsByRow
	}

	/// By body: the values the body binds that a `@Sendable` function captures, by `handingsByRow`, for a type that reads the
	/// value.
	///
	/// Each row leads to the rows of the callers that hand it on, so no other row leads to one. The work grows with what the
	/// bodies read and their calls hand.
	private func valuesCaptured(by handingsByRow: [RowOfBody: [HandingOfRow]]) -> [Int: Set<TypeBody.Answer>] {
		// A row is taken up a first time for what its type reads and once more for what a type beneath it reads.
		var rowsRead = Set<ReadRow>()
		var steps = 0
		for (index, body) in bodies.enumerated() {
			steps += body.reads.count
			for read in body.reads {
				if case let .row(row) = read.answer {
					rowsRead.insert(ReadRow(row: RowOfBody(body: index, row: Int(row)), isReadBeneath: false))
				}
			}
		}
		var rowsCaptured = Set<RowOfBody>()
		var valuesCaptured = [Int: Set<TypeBody.Answer>]()
		var pending = rowsRead.map { (read: $0, isCaptured: false) }
		while let (read, isCaptured) = pending.popLast() {
			steps += 1
			for handing in handingsByRow[read.row, default: []] where read.isReadBeneath || !handing.isForTypesBeneath {
				steps += 1
				let isCapturedAbove = isCaptured || handing.property.propertyType.isSendable
				if case let .row(above) = handing.answer {
					let above = ReadRow(row: RowOfBody(body: handing.caller, row: Int(above)), isReadBeneath: true)
					if isCapturedAbove ? rowsCaptured.insert(above.row).inserted : rowsRead.insert(above).inserted {
						pending.append((above, isCapturedAbove))
					}
				} else if isCapturedAbove {
					valuesCaptured[handing.caller, default: []].insert(handing.answer)
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return valuesCaptured
	}

	/// The positions of those `overrides` that a type gets from the builder of their label because that type and another, which
	/// another `Sendable` builder of the mock makes, both build the reader as one property. 2.4.6 writes that reader once for
	/// both, where no `@Sendable` function of the mock holds a second one. Whatever builds the reader in such a function has to
	/// be the type that the function makes, and a type beneath the mocked one has to hide the label from it.
	///
	/// The types that mocks share are gone through once for all of them. The work grows with the bodies’ calls and what they
	/// hand, with a few more steps for each call per 64 mocks that hand such an override.
	private func overridesHandedLikeTypesBuiltAlike(_ overrides: [OverrideOfOwnBuilder], handingsByRow: [RowOfBody: [HandingOfRow]]) -> PositionSet {
		let empty = PositionSet(count: overrides.count)
		var everyPosition = empty
		var positionsByRow = [RowOfBody: PositionSet]()
		var positionsByMadeType = [ObjectIdentifier: PositionSet]()
		var ownOverrides = [PositionSet](repeating: empty, count: bodies.count)
		for (position, override) in overrides.enumerated() {
			everyPosition.insert(position)
			ownOverrides[override.body].insert(position)
			let made = Int(bodies[override.body].calls[override.call].body)
			positionsByMadeType[ObjectIdentifier(bodies[made].scope.identity), default: empty].insert(position)
			positionsByRow[RowOfBody(body: made, row: override.row), default: empty].insert(position)
		}
		let madeBodies = Set(positionsByRow.keys.lazy.map(\.body))
		var positionsByReader = [BuiltType: PositionSet]()
		var steps = overrides.count
		for (index, made) in bodies.enumerated() where madeBodies.contains(index) {
			for call in made.calls {
				steps += call.answers.count
				for case let .row(row) in call.answers {
					if let positions = positionsByRow[RowOfBody(body: index, row: Int(row))] {
						steps += empty.words.count
						positionsByReader[builtType(by: call, of: made), default: empty].formUnion(positions)
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		guard !positionsByReader.isEmpty else { return empty }

		var callers = [Set<Int>](repeating: [], count: bodies.count)
		var readersBuilt = [PositionSet](repeating: empty, count: bodies.count)
		for (index, body) in bodies.enumerated() {
			for call in body.calls {
				callers[Int(call.body)].insert(index)
				if let positions = positionsByReader[builtType(by: call, of: body)] {
					readersBuilt[index].formUnion(positions)
				}
			}
		}
		let overridesAbove = PositionSet.unions(of: ownOverrides, reachedBy: callers, startingWith: empty)
		var handed = empty
		var notHanded = overridesHandedToReaders(overrides, building: Set(positionsByReader.keys), handingsByRow: handingsByRow)
		for (index, body) in bodies.enumerated() where body.isSendable {
			handed.formUnion(overridesAbove[index].intersection(readersBuilt[index]).subtracting(positionsByMadeType[ObjectIdentifier(body.scope.identity), default: empty]))
			for call in body.calls {
				let isMadeBySendableBuilder = body.items[Int(call.spot)].property.propertyType.isSendable
				notHanded.formUnion(overridesAbove[index].intersection(isMadeBySendableBuilder ? everyPosition : readersBuilt[Int(call.body)]))
			}
		}
		GenerationWork.record(2 * empty.words.count * bodies.reduce(bodies.count) { $0 + $1.calls.count }, by: .answeringReadsFromAbove)
		return handed.subtracting(notHanded)
	}

	/// The positions of those `overrides` that another call by the mocked type would hand as well, for one of `readers` that is
	/// built in a `@Sendable` function and from which no type beneath the mocked one hides the label. The work grows with what
	/// the bodies’ calls hand.
	private func overridesHandedToReaders(_ overrides: [OverrideOfOwnBuilder], building readers: Set<BuiltType>, handingsByRow: [RowOfBody: [HandingOfRow]]) -> PositionSet {
		var steps = 0
		var positionsByRow = [RowOfBody: [Int]]()
		let positionsByBody = [Int: [Int]](grouping: overrides.indices) { overrides[$0].body }
		for (index, positions) in positionsByBody {
			let calls = bodies[index].calls
			let positionsByAnswer = [TypeBody.Answer: [Int]](grouping: positions) { calls[overrides[$0].call].answers[overrides[$0].row] }
			for (callIndex, call) in calls.enumerated() {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					for position in positionsByAnswer[answer, default: []] where overrides[position].call != callIndex {
						positionsByRow[RowOfBody(body: Int(call.body), row: row), default: []].append(position)
					}
				}
			}
		}
		var pending = [HandingOfRow]()
		for (row, handings) in handingsByRow {
			steps += handings.count
			pending += handings.filter { bodies[$0.caller].isSendable && !$0.isForTypesBeneath && readers.contains(BuiltType(type: ObjectIdentifier(bodies[row.body].scope.identity), property: $0.property)) }
		}
		var positions = PositionSet(count: overrides.count)
		var rowsRead = Set<RowOfBody>()
		while let handing = pending.popLast() {
			steps += 1
			if case let .row(row) = handing.answer {
				let above = RowOfBody(body: handing.caller, row: Int(row))
				if rowsRead.insert(above).inserted {
					positionsByRow[above, default: []].forEach { positions.insert($0) }
					pending += handingsByRow[above, default: []]
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return positions
	}

	/// A type, built as one property.
	private struct BuiltType: Hashable {
		let type: ObjectIdentifier
		let property: Property
	}

	private func builtType(by call: TypeBody.Call, of body: TypeBody) -> BuiltType {
		BuiltType(type: ObjectIdentifier(bodies[Int(call.body)].scope.identity), property: body.items[Int(call.spot)].property)
	}

	/// A call of a body, by their indices.
	private struct CallOfBody: Hashable {
		let body: Int
		let call: Int
	}

	/// A row that a type reads: the type its body builds, or one beneath that.
	private struct ReadRow: Hashable {
		let row: RowOfBody
		let isReadBeneath: Bool
	}

	/// What a call of `caller` answers a row with.
	private struct HandingOfRow {
		let caller: Int
		let answer: TypeBody.Answer
		/// The property as which the caller builds the called type.
		let property: Property
		/// Whether only the types beneath the called one get it.
		let isForTypesBeneath: Bool
	}

	/// The rows among `optionalRowsByBody` that get no value where a mock's root gives none for the type itself. The work
	/// grows with those rows.
	func rowsHidden(optionalRowsByBody: [[OptionalRow]]) -> Set<RowOfBody> {
		GenerationWork.record(optionalRowsByBody.reduce(0) { $0 + $1.count }, by: .answeringReadsFromAbove)
		return Set(bodies.indices.lazy.flatMap { index in
			optionalRowsByBody[index].lazy.filter { optionalRow in
				optionalRow.isHidden || isCapturedNonSendableWrapper(values[Int(bodies[index].rows[optionalRow.row].value)], readBy: bodies[index])
			}.map { RowOfBody(body: index, row: $0.row) }
		})
	}

	/// The rows among `rowsLeftOut`, and among those of `rowsHidden` that they are handed to, that a type further in reads
	/// through though it is none of `rowsHidden`, or that what fills an open place reads: by body, in the rows’ order.
	///
	/// The work grows with what the bodies' calls hand, in a module that leaves out such a row.
	func rowsReadBeneath(_ rowsLeftOut: [RowOfBody], rowsHidden: Set<RowOfBody>) -> [Int: [Int]] {
		var steps = 0
		var callersByRow = [RowOfBody: [RowOfBody]]()
		var calledByRow = callersByRow
		var isReadThrough = Set<RowOfBody>()
		var pending = [RowOfBody]()
		for index in bodies.indices {
			for read in readsForPlaces(of: bodies[index]) {
				guard case let .row(above) = bodies[index].reads[Int(read)].answer else { continue }
				let row = RowOfBody(body: index, row: Int(above))
				if rowsHidden.contains(row), isReadThrough.insert(row).inserted {
					pending.append(row)
				}
			}
			for call in bodies[index].calls {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					guard case let .row(above) = answer, rowsHidden.contains(RowOfBody(body: index, row: Int(above))) else { continue }
					let (caller, called) = (RowOfBody(body: index, row: Int(above)), RowOfBody(body: Int(call.body), row: row))
					if rowsHidden.contains(called) {
						callersByRow[called, default: []].append(caller)
						calledByRow[caller, default: []].append(called)
					} else if isReadThrough.insert(caller).inserted {
						pending.append(caller)
					}
				}
			}
		}
		while let row = pending.popLast() {
			steps += 1
			pending += callersByRow[row, default: []].filter { isReadThrough.insert($0).inserted }
		}
		var isLeftOut = Set<RowOfBody>()
		pending = rowsLeftOut.filter(isReadThrough.contains)
		while let row = pending.popLast() {
			steps += 1
			guard isLeftOut.insert(row).inserted else { continue }
			pending += calledByRow[row, default: []].filter(isReadThrough.contains)
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return [Int: [RowOfBody]](grouping: isLeftOut, by: \.body).mapValues { $0.map(\.row).sorted() }
	}

	/// Whether a type that needs `needed` from above, by label, has no value to give a read of `value` that is further out.
	static func isHidden(_ value: TypeBody.ReadValue, by needed: [String: [TypeBody.ReadValue]]) -> Bool {
		needed[value.property.label, default: []].contains { form(of: value, givenBy: $0.property) == nil && form(of: $0, givenBy: value.property) == nil }
	}

	/// Whether what a type declares, `declared` by label, hides `value` from above it and gives it in no form.
	static func isHidden(_ value: TypeBody.ReadValue, byDeclarations declared: [String: [Property]]) -> Bool {
		declared[value.property.label]?.allSatisfy { form(of: value, givenBy: $0) == nil } == true
	}

	/// The labels that `body`, whose type needs them from above in another form, hands with `calls` to be read only if
	/// available. The work grows with the type's dependencies and what the calls hand.
	func labelsHidden(by body: TypeBody, from calls: [TypeBody.Call]) -> Set<String> {
		let needed = neededFromAbove(by: body)
		GenerationWork.record(body.scope.instantiable.dependencies.count, by: .answeringReadsFromAbove)
		guard !needed.isEmpty else { return [] }
		return calls.reduce(into: []) { labels, call in
			let rows = bodies[Int(call.body)].rows
			GenerationWork.record(rows.count, by: .answeringReadsFromAbove)
			labels.formUnion(rows.lazy.filter { !$0.isRequired }.map { values[Int($0.value)] }.filter { Self.isHidden($0, by: needed) }.map(\.property.label))
		}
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

	/// A row of a body that a caller may leave without a value.
	struct OptionalRow {
		/// The row's place among the rows of its body.
		let row: Int
		/// Whether what the body needs hides the row: whether the body’s type reads the value itself, not only for what
		/// fills its open places, and it or a type beneath it needs the label in another form. What a type beside a reader needs
		/// hides nothing from the reader, unless a loop leads from the reader to that type. Where the body is a call of another
		/// module's public mock, what fills the mock's places stands beside what the call hands it, and hides nothing.
		let isHidden: Bool
		/// Whether the body’s type or any type beneath it needs the label in another form, whichever type reads the value.
		let isHiddenByAnyType: Bool
		/// Whether the body’s type receives the value itself under its own label, and not only a type beneath it or a rename.
		let isReceivedByType: Bool
	}

	/// The reads of `body` that only what fills an open place of its type takes, by their index. Such a filler stands beneath
	/// the type, so what a type beside it needs hides nothing from it. What the type itself needs hides the label from all it
	/// builds, the places included.
	///
	/// The work grows with what the body hands its places and, where it has one, with the type's dependencies.
	func readsForPlaces(of body: TypeBody) -> Set<Int32> {
		let fields = Set(body.levelUses.lazy.flatMap(\.fields))
		GenerationWork.record(body.levelUses.count + fields.count, by: .answeringReadsFromAbove)
		guard !fields.isEmpty else { return [] }
		let neededByType = neededFromAbove(by: body)
		GenerationWork.record(body.scope.instantiable.dependencies.count, by: .answeringReadsFromAbove)
		return fields.filter { !Self.isHidden(values[Int(body.reads[Int($0)].value)], by: neededByType) }
	}

	/// The rows of `body` that a caller may leave without a value.
	///
	/// The work grows with the body's rows and, where it has such a row, with what its type reads.
	func optionalRows(of body: TypeBody) -> [OptionalRow] {
		GenerationWork.record(body.rows.count, by: .answeringReadsFromAbove)
		guard body.rows.contains(where: { !$0.isRequired }) else { return [] }
		GenerationWork.record(body.reads.count, by: .answeringReadsFromAbove)
		let optionalRows = body.rows.indices.filter { !body.rows[$0].isRequired && !body.rows[$0].readers.contains(.declaring) && !body.rows[$0].isEnteredWithLoop }
		// Only a value of the label can hide one, and a type at the end of a long chain has a row for each type above it.
		let labels = Set(optionalRows.lazy.map { values[Int(body.rows[$0].value)].property.label })
		let readersWhoseNeedHides: TypeBody.Readers = if case .libraryCall = body.kind, body.scope.publicMockCall != nil {
			.receivingOutsideFills
		} else {
			.receiving
		}
		let needed = [String: [TypeBody.ReadValue]](
			grouping: body.rows.lazy.filter { $0.isRequired && $0.readers.contains(readersWhoseNeedHides) && labels.contains(values[Int($0.value)].property.label) }.map { values[Int($0.value)] },
			by: \.property.label,
		)
		let readsForPlaces = readsForPlaces(of: body)
		let readByType = Set(body.reads.indices.lazy.filter { !readsForPlaces.contains(Int32($0)) }.map { body.reads[$0].value })
		let receivedByType: Set<Int32> = if case .type = body.kind {
			Set(body.reads.lazy.filter { read in
				let dependencies = body.scope.instantiable.dependencies
				return dependencies.indices.contains(Int(read.dependency)) && dependencies[Int(read.dependency)].source.isReceived
			}.map(\.value))
		} else {
			// What a library's call or a level reads is no dependency of a type, and none of it a rename.
			readByType
		}
		return optionalRows.map { row in
			let value = body.rows[row].value
			let isHiddenByAnyType = Self.isHidden(values[Int(value)], by: needed)
			return OptionalRow(
				row: row,
				isHidden: isHiddenByAnyType && !body.rows[row].isReadOnlyBeneath && readByType.contains(value),
				isHiddenByAnyType: isHiddenByAnyType,
				isReceivedByType: receivedByType.contains(value),
			)
		}
	}

	/// The rows that the body of index `index`, which is no mock's root, hands a body it calls only from an override: the
	/// call, the row of the body it calls, and the body's own. One is a row that the called type reads itself and that what its
	/// body needs hides (`optionalRowsByBody`): the mock's value reaches such a type only where the mocked type builds it. The
	/// other is a row that the body hands on around a loop, where its own type needs the label from above in another form.
	/// `loops` numbers the loop of calls each body is in. A `@Sendable` function cannot capture a
	/// wrapper that isn’t `Sendable`, so what a type built in one reads stays `nil` there, as in 2.4.6, and the mock compiles.
	///
	/// What a `Sendable` builder captures (`rowsCapturedByBuilders`), a loop hands on only through a property that a type
	/// outside the loop also enters it through (`entries`, `rowsHandedThroughEntries`), and only where a type beneath reads
	/// the value and nothing its own body needs hides the label (`rowsRead`), as in 2.4.6: SafeDI doesn’t know whether the
	/// value’s type is `Sendable`, and elsewhere a mock whose value isn’t compiles without the capture.
	///
	/// Where the body's own type needs the label in another form, the type it calls hides the value from its readers
	/// (`TypeBody.hidesFromReader(_:)`), unless it passes the value on to a type of the loop whose readers get it
	/// (`rowsPassedOnInLoops`), or to one at which a mock of a type outside the loop enters it by a property of the label and
	/// kind that the loop comes back to it by (`rowsPassedToEntries`): only such mocks hand that one the value
	/// (`TypeBody.ReadValue.loopEnteredFromOutside`), as in 2.4.6. Two differences are left, each only in trees whose own app
	/// 2.4.6 refuses once it holds the value. A type of the loop between the one that needs the label and the one the loop returns to has one row
	/// for the readers of both, so where one of them gets the value in a later round, the other does too, and 2.4.6 gives it
	/// `nil`. And where two types in the loop have a mock, or two outside it that enter it at different types, a reader that gets the value in a later round of
	/// one mock gets it in the other’s too; 2.4.6 answers for each mock apart, which takes work that grows with the mocks
	/// times the types.
	///
	/// The work grows with the type's dependencies and what the body's calls hand.
	func rowsLeftToOverrides(ofBody index: Int, handedInLoopsAmong loops: [Int], through entries: [LoopEntry: Set<String>], rowsHandedThroughEntries: Set<RowOfBody>, rowsRead: Set<RowOfBody>, rowsPassedOnInLoops: (byPublicMocks: Set<RowOfBody>, byOtherMocks: Set<RowOfBody>), rowsPassedToEntries: (handings: Set<HandingToRow>, rows: Set<RowOfBody>), rowsPassedToOwnEntries: RowsPassedToOwnEntries, rowsCapturedByBuilders: Set<RowOfBody>, optionalRowsByBody: [[OptionalRow]]) -> [(call: Int, row: Int, above: Int32, isHanded: Bool, isHiddenInPublicMocks: Bool, isHiddenInOtherMocks: Bool, loopEnteredFromOutside: Int?, loopEnteredThroughOwnProperty: Int?)] {
		let body = bodies[index]
		GenerationWork.record(body.calls.count, by: .answeringReadsFromAbove)
		guard body.calls.contains(where: { !optionalRowsByBody[Int($0.body)].isEmpty }) else { return [] }
		let dependencies = body.scope.instantiable.dependencies
		let neededByType = neededFromAbove(by: body)
		GenerationWork.record(dependencies.count, by: .answeringReadsFromAbove)
		return body.calls.enumerated().flatMap { call, called in
			let position = Int(body.items[Int(called.spot)].dependency)
			let isHandedInLoop = loops[index] == loops[Int(called.body)] && dependencies.indices.contains(position) && dependencies[position].isInstantiated
			let labelsNotHanded = entries[entry(by: called, of: body)]
			let function = releasedFunction(of: called, by: body)
			let isBuiltBySendableBuilder = body.items[Int(called.spot)].property.propertyType.isSendable
			let optionalRows = optionalRowsByBody[Int(called.body)]
			GenerationWork.record(optionalRows.count, by: .answeringReadsFromAbove)
			return optionalRows.compactMap { optionalRow -> (call: Int, row: Int, above: Int32, isHanded: Bool, isHiddenInPublicMocks: Bool, isHiddenInOtherMocks: Bool, loopEnteredFromOutside: Int?, loopEnteredThroughOwnProperty: Int?)? in
				let row = optionalRow.row
				let held = values[Int(bodies[Int(called.body)].rows[row].value)]
				guard case let .row(above) = called.answers[row],
				      bodies[Int(called.body)].rows[row].readers.contains(.receivingOutsideFills),
				      !held.isGivenOnlyByOverride, !held.passesUnprovided,
				      !isCapturedNonSendableWrapper(held, readBy: bodies[Int(called.body)])
				else { return nil }
				let isLeftToOverride = isLeftToOverride(called, row: row, isHiddenByCalledBody: optionalRow.isHidden, by: body)
				guard isLeftToOverride || isHandedInLoop && Self.isHidden(held, by: neededByType) else { return nil }
				let calledRow = RowOfBody(body: Int(called.body), row: row)
				let isPassedOnByPublicMocks = !isLeftToOverride && rowsPassedOnInLoops.byPublicMocks.contains(calledRow)
				let isPassedOnByOtherMocks = !isLeftToOverride && rowsPassedOnInLoops.byOtherMocks.contains(calledRow)
				let isPassedToEntry = rowsPassedToEntries.rows.contains(calledRow) || rowsPassedToEntries.handings.contains(HandingToRow(row: calledRow, function: function))
				let loopEnteredFromOutside = !isLeftToOverride && !isPassedOnByOtherMocks && isPassedToEntry ? loops[index] : nil
				let isPassedToOwnEntry = rowsPassedToOwnEntries.rows.contains(calledRow) || rowsPassedToOwnEntries.entriesByRow[calledRow]?.contains(entry(by: called, of: body)) == true
				let loopEnteredThroughOwnProperty = isHandedInLoop && !isLeftToOverride && !isPassedOnByPublicMocks && isPassedToOwnEntry ? loops[index] : nil
				let isCaptured = !held.property.propertyType.isSendable
					&& (body.isSendable || isBuiltBySendableBuilder || rowsCapturedByBuilders.contains(calledRow))
				let isHanded = !isCaptured || isHandedInLoop && rowsRead.contains(calledRow) && (labelsNotHanded?.contains(held.property.label) == false || rowsHandedThroughEntries.contains(calledRow))
				return (call, row, above, isHanded, !isPassedOnByPublicMocks, !isPassedOnByOtherMocks, loopEnteredFromOutside, loopEnteredThroughOwnProperty)
			}
		}
	}

	/// Whether `body`, which is no mock's root, hands `row` of the body that `called` calls only from an override, because what
	/// that body needs hides the label from its type.
	func isLeftToOverride(_ called: TypeBody.Call, row: Int, isHiddenByCalledBody: Bool, by body: TypeBody) -> Bool {
		let held = values[Int(bodies[Int(called.body)].rows[row].value)]
		guard isHiddenByCalledBody, !held.isGivenOnlyByOverride, !held.passesUnprovided, !isCapturedNonSendableWrapper(held, readBy: bodies[Int(called.body)]), case let .row(above) = called.answers[row] else { return false }
		return !body.rows[Int(above)].isRequired
	}

	/// The rows that a caller may leave without a value and whose value a `Sendable` builder of the row’s body, or of one it is
	/// handed to, captures. What such a row is handed on to may be left without a value too, so no other row leads to one. The
	/// work grows with what the bodies’ calls hand.
	func rowsCapturedByBuilders() -> Set<RowOfBody> {
		var callersByRow = [RowOfBody: [RowOfBody]]()
		var captured = Set<RowOfBody>()
		var steps = 0
		for index in bodies.indices {
			for call in bodies[index].calls {
				steps += call.answers.count
				let isMadeBySendableBuilder = bodies[index].items[Int(call.spot)].property.propertyType.isSendable
				for (row, answer) in call.answers.enumerated() {
					guard case let .row(above) = answer, !bodies[index].rows[Int(above)].isRequired else { continue }
					let caller = RowOfBody(body: index, row: Int(above))
					if isMadeBySendableBuilder {
						captured.insert(caller)
					} else {
						callersByRow[RowOfBody(body: Int(call.body), row: row), default: []].append(caller)
					}
				}
			}
		}
		var pending = Array(captured)
		while let row = pending.popLast() {
			steps += 1
			pending += callersByRow[row, default: []].filter { captured.insert($0).inserted }
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return captured
	}

	/// The properties through which what stands outside a loop of `loops` builds a type in it, and the labels that each hands
	/// nothing for. A type in a loop stands outside it where it is built through a property that no type in the loop builds it
	/// through, and hands no label on that it needs from above itself, nor the label of the `Sendable` builder that makes it there,
	/// which 2.4.6 leaves out for such a type. The work grows with the calls and the types'
	/// dependencies.
	func entries(intoLoops loops: [Int]) -> [LoopEntry: Set<String>] {
		var entries = [LoopEntry: Set<String>]()
		var entriesInLoops = Set<LoopEntry>()
		for index in bodies.indices {
			for call in bodies[index].calls {
				if loops[Int(call.body)] == loops[index] {
					entriesInLoops.insert(entry(by: call, of: bodies[index]))
				} else {
					entries[entry(by: call, of: bodies[index])] = []
				}
			}
		}
		// The label of the `Sendable` builder that makes each type standing outside, where every property that makes it there is one.
		let labelsOfBuildersByType = [ObjectIdentifier: Set<String>](
			entries.keys.lazy.filter { !entriesInLoops.contains($0) }.map { ($0.type, $0.form.isAnyInstantiator && $0.form.isSendable ? [$0.label] : []) },
			uniquingKeysWith: { $0.intersection($1) },
		)
		for index in bodies.indices {
			guard let labelsOfBuilders = labelsOfBuildersByType[ObjectIdentifier(bodies[index].scope.identity)] else { continue }
			let labelsNotHanded = labelsOfBuilders.union(neededFromAbove(by: bodies[index]).keys)
			GenerationWork.record(bodies[index].scope.instantiable.dependencies.count + bodies[index].calls.count * labelsNotHanded.count, by: .answeringReadsFromAbove)
			for call in bodies[index].calls where loops[Int(call.body)] == loops[index] {
				let entry = entry(by: call, of: bodies[index])
				entries[entry] = entries[entry]?.intersection(labelsNotHanded) ?? labelsNotHanded
			}
		}
		GenerationWork.record(bodies.reduce(0) { $0 + 2 * $1.calls.count }, by: .answeringReadsFromAbove)
		return entries
	}

	/// The property through which `body` makes `call`.
	func entry(by call: TypeBody.Call, of body: TypeBody) -> LoopEntry {
		let property = body.items[Int(call.spot)].property
		return LoopEntry(label: property.label, form: property.propertyType, type: ObjectIdentifier(bodies[Int(call.body)].scope.identity))
	}

	/// The property through which `body` makes `call`, in the form that stands for each kind of property that 2.4.6 writes one
	/// function for: a constant and a value created lazily share it, and either kind of instantiator has its own.
	func releasedFunction(of call: TypeBody.Call, by body: TypeBody) -> LoopEntry {
		let entry = entry(by: call, of: body)
		return entry.form.isAnyInstantiator ? entry : LoopEntry(label: entry.label, form: .constant, type: entry.type)
	}

	/// Three sets of rows. `rowsRead` holds each row that a type of any body reads where nothing its body needs hides the label
	/// (`optionalRowsByBody`), and each that leads to one. `rows` holds each that a loop of `loops` hands on through one of
	/// `entries` to such a type, before a type that needs the label in another form hides the value. `rowsPassedOn` holds each
	/// that a loop hands on, through any property, to a type in the loop that reads it itself or builds a reader outside the
	/// loop, where no type on the way, the row's own among them, needs the label in another form, and a mocked type hands
	/// that type, and the one that builds it in the loop, the value on such a way too. `rowsPassedToEntries` holds what a
	/// loop hands on to a type at which a mock of a type outside the loop enters it with the value, where both build the type
	/// through one function of 2.4.6 (`releasedFunction(of:by:)`): the `handings` that make the type, and the `rows` that lead to one.
	///
	/// A caller may leave each row that `optionalRowsByBody` lists without a value, and so each it is handed on to. The work
	/// grows with the bodies’ dependencies and reads and what their calls hand.
	func rowsHandedThroughEntries(_ entries: [LoopEntry: Set<String>], intoLoops loops: [Int], optionalRowsByBody: [[OptionalRow]]) -> (rows: Set<RowOfBody>, rowsRead: Set<RowOfBody>, rowsPassedOn: (byPublicMocks: Set<RowOfBody>, byOtherMocks: Set<RowOfBody>), rowsPassedToEntries: (handings: Set<HandingToRow>, rows: Set<RowOfBody>), rowsPassedToOwnEntries: RowsPassedToOwnEntries) {
		var callersByRow = [RowOfBody: [(row: RowOfBody, function: LoopEntry, entry: LoopEntry, isInLoop: Bool, isEntry: Bool, isHiddenByCaller: Bool)]]()
		// The rows a mocked type hands a value, and what each row is handed on to by a type that doesn't hide it.
		var handedByPublicMocks = Set<RowOfBody>()
		var handedByOtherMocks = Set<RowOfBody>()
		var calledRowsByRow = [RowOfBody: [RowOfBody]]()
		// What enters a loop: the row, and the caller's own that gives it the value, or none where a mocked type outside does.
		var rowsEntered = [(row: RowOfBody, above: RowOfBody?, function: LoopEntry)]()
		// The rows a public mock hands a value where it enters a loop through the loop's own property, and that property.
		var rowsEnteredThroughOwnProperty = [(row: RowOfBody, entry: LoopEntry)]()
		var steps = 0
		let neededByBody = bodies.map(neededFromAbove(by:))
		for index in bodies.indices {
			steps += bodies[index].scope.instantiable.dependencies.count + bodies[index].reads.count
			for call in bodies[index].calls {
				steps += call.answers.count
				let isInLoop = loops[Int(call.body)] == loops[index]
				let labelsNotHanded = entries[entry(by: call, of: bodies[index])]
				let function = releasedFunction(of: call, by: bodies[index])
				for (row, answer) in call.answers.enumerated() {
					let value = values[Int(bodies[Int(call.body)].rows[row].value)]
					let calledRow = RowOfBody(body: Int(call.body), row: row)
					if !Self.isHidden(value, by: neededByBody[index]) {
						let isUnhiddenEntry = !isInLoop && !Self.isHidden(value, by: neededByBody[Int(call.body)])
						if bodies[index].isRoot {
							if bodies[index].isPublicMock {
								handedByPublicMocks.insert(calledRow)
							} else {
								handedByOtherMocks.insert(calledRow)
							}
							if isUnhiddenEntry, bodies[index].handsValueInEveryRound(ofLoop: loops[Int(call.body)]) {
								rowsEntered.append((calledRow, nil, function))
							}
							if isUnhiddenEntry, bodies[index].loopsEnteredThroughOwnProperty.contains(loops[Int(call.body)]) {
								rowsEnteredThroughOwnProperty.append((calledRow, entry(by: call, of: bodies[index])))
							}
						} else if case let .row(above) = answer {
							let row = RowOfBody(body: index, row: Int(above))
							calledRowsByRow[row, default: []].append(calledRow)
							if isUnhiddenEntry {
								rowsEntered.append((calledRow, row, function))
							}
						}
					}
					guard case let .row(above) = answer, !Self.isHidden(value, by: neededByBody[Int(call.body)]) else { continue }
					let isEntry = isInLoop && labelsNotHanded?.contains(value.property.label) == false
					callersByRow[calledRow, default: []].append((RowOfBody(body: index, row: Int(above)), function, entry(by: call, of: bodies[index]), isInLoop, isEntry, Self.isHidden(value, by: neededByBody[index])))
				}
			}
		}
		/// `rows`, and every row that leads to one of them, by calls inside a loop alone or by any.
		func rowsLeading(to rows: Set<RowOfBody>, inLoopsAlone: Bool) -> Set<RowOfBody> {
			var leading = rows
			var pending = Array(rows)
			while let row = pending.popLast() {
				steps += 1
				pending += callersByRow[row, default: []].filter { !inLoopsAlone || $0.isInLoop }.map(\.row).filter { leading.insert($0).inserted }
			}
			return leading
		}
		let readByType = rowsReadUnhidden(optionalRowsByBody: optionalRowsByBody)
		let read = rowsLeading(to: readByType, inLoopsAlone: false)
		let handed = rowsLeading(to: Set(read.lazy.flatMap { callersByRow[$0, default: []].lazy.filter(\.isEntry).map(\.row) }), inLoopsAlone: true)
		/// Adds to `rows` what each is handed on to by types that don't hide it.
		func addRowsHandedOn(from rows: inout Set<RowOfBody>) {
			var pending = Array(rows)
			while let row = pending.popLast() {
				steps += 1
				pending += calledRowsByRow[row, default: []].filter { rows.insert($0).inserted }
			}
		}
		addRowsHandedOn(from: &handedByPublicMocks)
		addRowsHandedOn(from: &handedByOtherMocks)
		// A type has a second body where a `@Sendable` function builds it, which only a later round may reach.
		func valueOfType(_ row: RowOfBody) -> ValueOfType {
			ValueOfType(type: ObjectIdentifier(bodies[row.body].scope.identity), value: bodies[row.body].rows[row.row].value)
		}
		/// What hands `row` on in its loop, and doesn't hide the value.
		func rowsPassing(_ row: RowOfBody) -> [RowOfBody] {
			let callers = callersByRow[row, default: []]
			steps += 1 + callers.count
			return callers.filter { $0.isInLoop && !$0.isHiddenByCaller }.map(\.row)
		}
		// A type builds many readers through one row, whose callers are looked through once.
		let readInLoops = readByType.union(read.lazy.flatMap { callersByRow[$0, default: []].lazy.filter { !$0.isInLoop }.map(\.row) })
		/// What a loop passes on where `handedByMocks` holds what the mocks of either kind hand on, public or not.
		func rowsPassedOn(handedByMocks: Set<RowOfBody>, arePublic: Bool) -> Set<RowOfBody> {
			let handedInFirstRound = Set(handedByMocks.lazy.map(valueOfType))
			let mockedTypes = Set(bodies.lazy.filter { $0.isRoot && $0.isPublicMock == arePublic }.map(\.scope.instantiable.concreteInstantiable))
			var passedOn = Set<RowOfBody>()
			var pending = readInLoops.filter { handedInFirstRound.contains(valueOfType($0)) }.flatMap(rowsPassing).filter { row in
				(mockedTypes.contains(bodies[row.body].scope.instantiable.concreteInstantiable) || handedInFirstRound.contains(valueOfType(row))) && passedOn.insert(row).inserted
			}
			while let row = pending.popLast() {
				pending += rowsPassing(row).filter { passedOn.insert($0).inserted }
			}
			return passedOn
		}
		// One mock's answers change nothing about those of a mock of the other kind, as 2.4.6 answers for each mock apart.
		let passedOn = (
			byPublicMocks: rowsPassedOn(handedByMocks: handedByPublicMocks, arePublic: true),
			byOtherMocks: rowsPassedOn(handedByMocks: handedByOtherMocks, arePublic: false),
		)
		// 2.4.6 builds a type through one function per label and kind of property. So a mock that enters a loop at a type hands it
		// the value again only where the loop comes back to it through the function that the mock entered by.
		steps += rowsEntered.count + callersByRow.count
		let handingsEntered = Set(rowsEntered.lazy.filter { $0.above.map(handedByOtherMocks.contains) != false }.map { HandingOfValue(value: valueOfType($0.row), function: $0.function) })
		var passedToEntries = (handings: Set<HandingToRow>(), rows: Set<RowOfBody>())
		var pending = [RowOfBody]()
		for (row, callers) in callersByRow where read.contains(row) {
			steps += callers.count
			for caller in callers where caller.isInLoop && handingsEntered.contains(HandingOfValue(value: valueOfType(row), function: caller.function)) {
				passedToEntries.handings.insert(HandingToRow(row: row, function: caller.function))
				if !caller.isHiddenByCaller, passedToEntries.rows.insert(caller.row).inserted {
					pending.append(caller.row)
				}
			}
		}
		while let row = pending.popLast() {
			pending += rowsPassing(row).filter { passedToEntries.rows.insert($0).inserted }
		}
		var passedToOwnEntries = RowsPassedToOwnEntries()
		if !rowsEnteredThroughOwnProperty.isEmpty {
			// 2.4.6 writes one function for each property that builds a type, so only a way back through that property reaches the
			// function that holds the value.
			var entriesByValue = [ValueOfType: Set<LoopEntry>]()
			for entered in rowsEnteredThroughOwnProperty {
				entriesByValue[valueOfType(entered.row), default: []].insert(entered.entry)
			}
			steps += rowsEnteredThroughOwnProperty.count + callersByRow.count
			for row in callersByRow.keys where read.contains(row) {
				passedToOwnEntries.entriesByRow[row] = entriesByValue[valueOfType(row)]
			}
			pending = passedToOwnEntries.entriesByRow.flatMap { row, entries in
				callersByRow[row, default: []].lazy.filter { $0.isInLoop && !$0.isHiddenByCaller && entries.contains($0.entry) }.map(\.row)
			}.filter { passedToOwnEntries.rows.insert($0).inserted }
			while let row = pending.popLast() {
				pending += rowsPassing(row).filter { passedToOwnEntries.rows.insert($0).inserted }
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return (handed, read, passedOn, passedToEntries, passedToOwnEntries)
	}

	/// The rows that the bodies’ own types read, but for those that what their body needs hides (`optionalRowsByBody`). The work
	/// grows with the bodies’ reads and those rows.
	private func rowsReadUnhidden(optionalRowsByBody: [[OptionalRow]]) -> Set<RowOfBody> {
		Set(bodies.indices.lazy.flatMap { index in
			let hiddenRows = Set(optionalRowsByBody[index].lazy.filter(\.isHidden).map(\.row))
			return bodies[index].reads.compactMap { read -> RowOfBody? in
				guard case let .row(row) = read.answer, !hiddenRows.contains(Int(row)) else { return nil }
				return RowOfBody(body: index, row: Int(row))
			}
		})
	}

	/// The rows that a type reads, but for those that what its body needs hides, and each row that leads to one. The work grows
	/// with the bodies’ rows and reads and what their calls hand.
	func rowsLeadingToReader() -> Set<RowOfBody> {
		var callersByRow = [RowOfBody: [RowOfBody]]()
		for index in bodies.indices {
			for call in bodies[index].calls {
				for case let (row, .row(above)) in call.answers.enumerated() {
					callersByRow[RowOfBody(body: Int(call.body), row: row), default: []].append(RowOfBody(body: index, row: Int(above)))
				}
			}
		}
		var read = rowsReadUnhidden(optionalRowsByBody: bodies.map(optionalRows(of:)))
		var pending = Array(read)
		while let row = pending.popLast() {
			pending += callersByRow[row, default: []].filter { read.insert($0).inserted }
		}
		GenerationWork.record(read.count + bodies.reduce(0) { $0 + $1.reads.count + $1.calls.reduce(0) { $0 + $1.answers.count } }, by: .answeringReadsFromAbove)
		return read
	}

	/// The value of the index `value` that the type `type` reads.
	private struct ValueOfType: Hashable {
		let type: ObjectIdentifier
		let value: Int32
	}

	/// The value `value` that a function of 2.4.6 hands the type it builds.
	private struct HandingOfValue: Hashable {
		let value: ValueOfType
		let function: LoopEntry
	}

	/// The row `row` that a function of 2.4.6 hands the type it builds.
	struct HandingToRow: Hashable {
		let row: RowOfBody
		let function: LoopEntry
	}

	/// Rows that a loop hands on to the type at which a public mock enters it, through the property by which that mock builds
	/// the type too.
	struct RowsPassedToOwnEntries {
		/// By row of such a type: the properties by which public mocks build it. A call hands the value through one of them.
		var entriesByRow = [RowOfBody: Set<LoopEntry>]()
		/// The rows that a type of the loop hands on to such a call without hiding the value, and those that lead to them.
		var rows = Set<RowOfBody>()
	}

	/// A property of the label `label` and the form `form` that builds the type `type`.
	struct LoopEntry: Hashable {
		let label: String
		let form: Property.PropertyType
		let type: ObjectIdentifier
	}

	/// Whether `body`, where it reads `value` from above, would be a `@Sendable` function that captures a wrapper that isn’t
	/// `Sendable`.
	private func isCapturedNonSendableWrapper(_ value: TypeBody.ReadValue, readBy body: TypeBody) -> Bool {
		body.isSendable && value.property.propertyType.isNonSendableWrapper
	}

	/// Whether `answer` is a row of `body` that only an override of a mock gives.
	private func isGivenOnlyByOverride(_ answer: TypeBody.Answer, in body: TypeBody) -> Bool {
		if case let .row(above) = answer {
			values[Int(body.rows[Int(above)].value)].isGivenOnlyByOverride
		} else {
			false
		}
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

/// Which readers of a lazy wrapper’s instance a mock hands what a test sets (`TypeBodies.instancesThatTestsSet()`). An app gives
/// such a reader `nil`, so the fewer a mock serves, the nearer it is to an app. The rule starts from the readers that 2.4.6
/// serves in either order of the mocked type’s properties, and doesn’t serve exactly those.
///
/// A public mock hands it to each. So does any other mock where a type beneath the mocked type makes the value at once and hands
/// it to the same reader. Else only a dependency loop gets it, on which some type reads the value or hands it on to another type
/// on it. `WaysIntoLoop` says when, by the properties through which the mocked type builds types on the loop. A type outside the
/// loop then gets it to hand it to the loop, where it or a type beneath it builds types on the loop through two properties, or
/// where nothing makes the value and the mocked type hands it to a loop directly too.
///
/// `GraphFuzzerSetLazyMockValueInLoopDraw` lists the ways into a loop with one reader, for which the answer is 2.4.6’s: it
/// follows from which functions a mock shared between the calls of a loop. In other loops, such as those of a type that builds
/// itself, with two readers, or with a type between the mocked type and the loop, a mock here leaves out some readers that 2.4.6
/// serves, and serves a few that 2.4.6 gives `nil`.
///
/// The work grows with the calls of the module’s bodies and what they hand, once per module. An answer takes a few look-ups.
private struct WaysOfSetInstances {
	/// The loop that each body is on: the bodies that lead to each other through their calls, or the body alone.
	private let loops: [Int]
	/// The loops on which a body calls another one on it, or itself.
	private let loopsWithCalls: Set<Int>
	/// The rows that a type on a loop reads itself or hands on to another type on it, and those that lead to one.
	private let rowsReadOnLoops: Set<RowOfBody>
	/// The rows of types outside a loop that build one through two properties and hand it the value, and those that lead to one.
	private let rowsEnteringLoopTwice: Set<RowOfBody>
	/// The loops that a mocked type hands the instance of a property to, where nothing beneath it makes the value but lazily.
	private let loopsHanded: Set<LoopHanded>
	/// The mocked types that hand the instance of a property to a loop, by that property.
	private let rootsHandingToLoops: [Property: Set<Int>]
	/// The rows that a value made beneath a mocked type reaches, or that lead to one it reaches.
	private let rowsGiven: Set<RowOfBody>
	/// The rows that a value made at once reaches, or that lead to one it reaches.
	private let rowsGivenAtOnce: Set<RowOfBody>
	/// The bodies that make the value of a property at once and hand it on, and those that lead to one, by that property.
	private let bodiesReachingValue: [Property: Set<Int>]

	/// A body that a body on the same loop builds, with the property it is built through.
	private struct BodyBuilt: Hashable {
		let body: Int32
		let entry: TypeBodies.LoopEntry
	}

	private struct LoopHanded: Hashable {
		let root: Int
		let loop: Int
		let property: Property
	}

	/// The calls through which a mocked type builds types on one loop that take one value. A call through a property that the
	/// loop itself builds the same type through is a way of the loop’s own.
	private struct WaysIntoLoop {
		/// The bodies that the calls that aren’t the loop’s own ways build, once for each call.
		var bodies = [Int32]()
		/// Whether one of them reads the value itself.
		var readsItself = false
		/// Whether one of them hands it on within the loop.
		var handsOn = false
		/// Whether one of them hands it to a type outside the loop.
		var handsOut = false
		/// Whether something beneath the mocked type makes the value.
		var isGiven = false
		var hasLoopsOwn = false
		/// Whether a way of the loop’s own leads to a type that reads the value or hands it to one outside the loop.
		var loopsOwnLeadsToReader = false

		/// Whether the types get what a test sets, where the mocked type builds a type on the loop through `callCount` properties
		/// and `readerCount` types on it read the value or hand it to a type outside it.
		func areHandedSetInstance(callCount: Int, readerCount: Int) -> Bool {
			if bodies.isEmpty {
				// The mocked type builds each as the loop does, so its readers get what the loop hands them.
				false
			} else if readerCount > 1, callCount > 1 {
				// One reader’s answer is every reader’s here, so some get the value that 2.4.6 gives `nil`.
				handsOn || readsItself && !hasLoopsOwn || !isGiven
			} else if loopsOwnLeadsToReader, callCount != bodies.count + 1 || Set(bodies).count > 1 {
				// The loop’s own way hands the reader nothing, and the other ways don’t outweigh it.
				false
			} else if isGiven {
				// The value made beneath the mocked type is handed to a reader directly, or on from one type of the loop to the next.
				handsOn && (loopsOwnLeadsToReader ? bodies.count > 1 && !readsItself : callCount > 1) || readsItself && !hasLoopsOwn
			} else {
				// Only the mocked type has the value, and a single way in that ends at its reader gives it `nil`, as in an app.
				bodies.count > 1 || !readsItself && !handsOut
			}
		}
	}

	init(to properties: Set<Property>, in module: TypeBodies, steps: inout Int) {
		let bodies = module.bodies
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies.map { Set($0.calls.map { Int($0.body) }) })
		var loopsWithCalls = Set<Int>()
		var entriesOnLoops = Set<BodyBuilt>()
		var callCounts = [[Int]: Int]()
		var callers = [[Int]](repeating: [], count: bodies.count)
		var rowsAbove = [RowOfBody: [RowOfBody]]()
		var rowsBeneath = [RowOfBody: [RowOfBody]]()
		var given = [RowOfBody]()
		var givenAtOnce = [RowOfBody]()
		var makersByProperty = [Property: Set<Int>]()
		for (index, body) in bodies.enumerated() {
			steps += 1 + body.calls.count
			for call in body.calls {
				let called = Int(call.body)
				callers[called].append(index)
				if body.isRoot {
					callCounts[[index, loops[called]], default: 0] += 1
				} else if loops[index] == loops[called] {
					loopsWithCalls.insert(loops[index])
					entriesOnLoops.insert(BodyBuilt(body: call.body, entry: module.entry(by: call, of: body)))
				}
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					let property = module.values[Int(bodies[called].rows[row].value)].property
					guard properties.contains(property) else { continue }
					let calledRow = RowOfBody(body: called, row: row)
					if case let .row(above) = answer {
						rowsAbove[calledRow, default: []].append(RowOfBody(body: index, row: Int(above)))
						rowsBeneath[RowOfBody(body: index, row: Int(above)), default: []].append(calledRow)
					} else if !body.isRoot, call.forms[row].contains(.exists) {
						given.append(calledRow)
						if !call.forms[row].contains(.isDeclaredLazy) {
							givenAtOnce.append(calledRow)
							makersByProperty[property, default: []].insert(index)
						}
					}
				}
			}
		}
		/// `rows`, and what leads to any of them.
		func leading(to rows: [RowOfBody]) -> Set<RowOfBody> {
			var reached = Set(rows)
			var pending = rows
			while let row = pending.popLast() {
				let others = rowsAbove[row] ?? []
				steps += 1 + others.count
				pending += others.filter { reached.insert($0).inserted }
			}
			return reached
		}
		var rowsRead = [RowOfBody]()
		for (index, body) in bodies.enumerated() where loopsWithCalls.contains(loops[index]) {
			steps += body.reads.count
			for read in body.reads {
				guard case let .row(row) = read.answer, properties.contains(module.values[Int(body.rows[Int(row)].value)].property) else { continue }
				rowsRead.append(RowOfBody(body: index, row: Int(row)))
			}
		}
		let rowsReadByOwnBody = Set(rowsRead)
		var rowsHandedOnInLoops = Set<RowOfBody>()
		var rowsHandedOutOfLoops = Set<RowOfBody>()
		for (row, beneath) in rowsBeneath where loopsWithCalls.contains(loops[row.body]) {
			steps += beneath.count
			if beneath.contains(where: { loops[$0.body] == loops[row.body] }) {
				rowsHandedOnInLoops.insert(row)
			}
			if beneath.contains(where: { loops[$0.body] != loops[row.body] }) {
				rowsHandedOutOfLoops.insert(row)
			}
		}
		let rowsReadOnLoops = leading(to: Array(rowsReadByOwnBody.union(rowsHandedOnInLoops)))
		var rowsHandedByTwoCalls = [RowOfBody]()
		for (index, body) in bodies.enumerated() where !body.isRoot {
			steps += body.calls.count
			let callsOfLoops = Dictionary(grouping: body.calls.filter { [loopsWithCalls] in loops[Int($0.body)] != loops[index] && loopsWithCalls.contains(loops[Int($0.body)]) }, by: { loops[Int($0.body)] })
			for call in callsOfLoops.values.lazy.filter({ $0.count > 1 }).joined() {
				for (row, answer) in call.answers.enumerated() {
					guard case let .row(above) = answer, rowsReadOnLoops.contains(RowOfBody(body: Int(call.body), row: row)) else { continue }
					rowsHandedByTwoCalls.append(RowOfBody(body: index, row: Int(above)))
				}
			}
		}
		rowsEnteringLoopTwice = leading(to: rowsHandedByTwoCalls)
		self.rowsReadOnLoops = rowsReadOnLoops
		/// `rows`, what they are handed on to, and what leads to any of these.
		func connected(_ rows: [RowOfBody]) -> Set<RowOfBody> {
			var reached = Set(rows)
			var pending = rows
			while let row = pending.popLast() {
				let others = rowsBeneath[row] ?? []
				steps += 1 + others.count
				pending += others.filter { reached.insert($0).inserted }
			}
			return leading(to: Array(reached))
		}
		let rowsGiven = connected(given)
		self.rowsGiven = rowsGiven
		rowsGivenAtOnce = connected(givenAtOnce)
		bodiesReachingValue = makersByProperty.mapValues { makers in
			var reached = makers
			var pending = Array(makers)
			while let body = pending.popLast() {
				steps += 1 + callers[body].count
				pending += callers[body].filter { reached.insert($0).inserted }
			}
			return reached
		}
		self.loops = loops
		self.loopsWithCalls = loopsWithCalls
		var readerCounts = [Property: [Int: Int]]()
		for row in rowsReadByOwnBody.union(rowsHandedOutOfLoops) {
			readerCounts[module.values[Int(bodies[row.body].rows[row.row].value)].property, default: [:]][loops[row.body], default: 0] += 1
		}
		var waysIntoLoops = [LoopHanded: WaysIntoLoop]()
		for (index, body) in bodies.enumerated() where body.isRoot {
			for call in body.calls where loopsWithCalls.contains(loops[Int(call.body)]) {
				steps += call.answers.count
				let isLoopsOwn = entriesOnLoops.contains(BodyBuilt(body: call.body, entry: module.entry(by: call, of: body)))
				for row in call.answers.indices {
					let property = module.values[Int(bodies[Int(call.body)].rows[row].value)].property
					guard properties.contains(property) else { continue }
					let calledRow = RowOfBody(body: Int(call.body), row: row)
					let loop = LoopHanded(root: index, loop: loops[calledRow.body], property: property)
					var ways = waysIntoLoops[loop] ?? WaysIntoLoop()
					if isLoopsOwn {
						ways.hasLoopsOwn = true
						ways.loopsOwnLeadsToReader = ways.loopsOwnLeadsToReader || rowsReadByOwnBody.contains(calledRow) || rowsHandedOutOfLoops.contains(calledRow)
					} else {
						ways.bodies.append(call.body)
						ways.readsItself = ways.readsItself || rowsReadByOwnBody.contains(calledRow)
						ways.handsOn = ways.handsOn || rowsHandedOnInLoops.contains(calledRow)
						ways.handsOut = ways.handsOut || rowsHandedOutOfLoops.contains(calledRow)
						ways.isGiven = ways.isGiven || rowsGiven.contains(calledRow)
					}
					waysIntoLoops[loop] = ways
				}
			}
		}
		let loopsHanded = Set(waysIntoLoops.filter { loop, ways in ways.areHandedSetInstance(callCount: callCounts[[loop.root, loop.loop]] ?? 0, readerCount: readerCounts[loop.property]?[loop.loop] ?? 0) }.keys)
		self.loopsHanded = loopsHanded
		rootsHandingToLoops = Dictionary(grouping: loopsHanded, by: \.property).mapValues { Set($0.map(\.root)) }
	}

	/// Whether `root` hands `instance` to `row` of the body that `call`, one of its own, builds.
	func hands(_ instance: Property, at call: TypeBody.Call, of root: Int, to row: Int, in module: TypeBodies) -> Bool {
		let calledRow = RowOfBody(body: Int(call.body), row: row)
		if module.bodies[root].isPublicMock || rowsGivenAtOnce.contains(calledRow) && bodiesReachingValue[instance]?.contains(root) == true {
			return true
		} else if loopsWithCalls.contains(loops[calledRow.body]) {
			return loopsHanded.contains(LoopHanded(root: root, loop: loops[calledRow.body], property: instance))
		} else {
			return rowsReadOnLoops.contains(calledRow) && (rowsEnteringLoopTwice.contains(calledRow) || !rowsGiven.contains(calledRow) && rootsHandingToLoops[instance]?.contains(root) == true)
		}
	}
}
