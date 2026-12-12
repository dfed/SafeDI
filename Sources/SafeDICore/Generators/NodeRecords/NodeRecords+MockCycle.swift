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

/// A cycle of a mock root's world.
///
/// A mock's function on a cycle cannot tell from its text whether a call of it enters a new place or returns to one a
/// function above it entered: the builders that close the cycle are called when the mock runs, as often as the test
/// calls them. So each call of a function that a path can close on looks its slot up among the places entered above the
/// call (`ReservedName.mockEnteringFunctionName`, which `mock()` declares once: `MockEnteredSlot`'s declaration): a
/// place found there is the one entered before, whose configuration the function reads, as the mock's walk reads the
/// override of the nearest place on the path that builds the same property (`MockLowering.AncestorOverridePath`);
/// otherwise the call enters a new place with the configuration it hands. The function is handed that configuration
/// and the places entered, its own included, in one argument (`ReservedName.mockEnteredPlacesParameterName`), so it
/// begins with no statement of its own and is as long as a function on no cycle. No record of the form is a closer's
/// alone: a call that closes a cycle and a call that enters it hand the same argument
/// (`mockArgumentsHanded(to:labeled:by:in:slots:)`), and the node's record is the mock construction record with it.
///
/// A configuration has no field for a child along an edge the module's configurations leave out, which keeps a
/// configuration from holding itself (`DependencyTreeGenerator.computeCycleEdges(in:)`), so a call along such an edge
/// hands an empty configuration: the function called finds its place among those entered, or builds as a mock with no
/// override does, which is what the walk builds beneath such an edge.
extension NodeRecords {
	/// The refusals of stage 1 a node on a cycle of a mock root's world discharges: `cycle`.
	static func mockCycleDischarges(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Set<NodeRecordRefusal> {
		world.isOnCycle(declaration) ? [.cycle] : []
	}

	/// Whether the configuration of `parent`'s type has no field for `declaration`, which `parent` builds: the edge between
	/// their types is one the module's configurations leave out. The root's overrides are no configuration of its type,
	/// and hold a field for every child the root builds.
	static func mockConfigurationLeavesOut(_ declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		let edgesLeftOut = world.mockRootNames.edgesConfigurationsLeaveOut
		// Nearly every mock's module has no such edge, and spelling the types is most of the question's cost.
		guard parent != world.rootDeclaration, !edgesLeftOut.isEmpty else { return false }
		return edgesLeftOut.contains(ScopeGenerator.CycleEdge(
			parent: world.scope(of: parent).instantiable.concreteInstantiable.asSource,
			child: world.scope(of: declaration).instantiable.concreteInstantiable.asSource,
		))
	}

	/// What a call in the body of `parent`'s place hands the function of `declaration`, a node of a mock root's world that
	/// takes the places entered (`takesMockEnteredPlaces(_:in:)`): one argument, the node's configuration with the places
	/// entered. The configuration handed is the field named `label` of the configuration `parent`'s body reads, or an
	/// empty one along an edge the configurations leave out, which enters the node's place left out where a construction
	/// at or beneath the node reads a field of its configuration (`MockEnteredSlots.mayBeEnteredLeftOutByDeclaration`);
	/// a call from a place that may itself be entered so hands a new configuration where it was. The places are those `parent`'s body holds: its function's
	/// own argument, or `mock()`'s own value, with none entered, in the root's body, in the body of a function that takes
	/// none, and in that of a function that takes them in the other form, left out there where its own were. Such a
	/// function is on no cycle and between no two places of one configuration, so no place entered
	/// above it is one a function beneath it reads. The call looks the node's slot up among them where a path can close
	/// on the node, for the nearest configuration of its type too where several slots build that type; enters the
	/// nearest place of its type alone for a node on no cycle that a slot of its configuration is entered beneath; and
	/// otherwise only hands the places on. A built place in each body that holds it
	/// (`mockPlace(_:record:of:builtBy:in:slots:)`) and a call that closes a cycle on the node both take their argument
	/// from here, so two calls of one function differ only by who calls.
	static func mockArgumentsHanded(to declaration: DeclarationID, labeled label: String, by parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> [PassedArgument] {
		// A call of another module's public mock is handed the called mock's overrides, or its override closure
		// (`publicMockCallEnteredOverrides(of:in:)`). A node a closure overrides is handed none, as its override's type is
		// optional (`isConfigured(_:in:)`).
		let none: ValuePath = publicMockCallEnteredOverrides(of: declaration, in: world)?.none ?? (isConfigured(declaration, in: world)
			? .emptyInitialization(mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world))
			: .spliced([.text("nil")]))
		// A parent that hands the declaration its places is in the declaration's group, and is handed the same form; any
		// other hands `mock()`'s own with none entered (`handsMockEnteredPlaces(from:to:in:)`), left out as below.
		let form = mockEnteredPlacesDeclarationForm(handedTo: declaration, in: slots)
		let handsPlaces = handsMockEnteredPlaces(from: parent, to: declaration, in: slots)
		let noneEntered = ValuePath.rootDeclaration(form.noneEnteredName)
		// A parent that takes the places in the other form hands `mock()`'s with none entered, left out where its own
		// place was entered left out: no construction beneath reads a configuration another lap stored. A declaration built
		// in a `@Sendable` function of its own is handed them inside a closure that cannot capture the parent's plain
		// places to ask, so it is handed `mock()`'s with none entered, and
		// the configuration its parent's body binds before the closure: such a configuration is made afresh where the
		// parent's place is left out, whose defaults in the `Sendable` form are read per construction, as the walk reads them.
		let handsParentsLeftOutMark = !handsPlaces && takesMockEnteredPlaces(parent, in: slots) && slots.mayBeEnteredLeftOutByDeclaration[Int(parent)] && !isBuiltInSendableFunction(declaration, in: world)
		let held: ValuePath = if handsPlaces {
			.passedArgument(ReservedName.mockEnteredPlacesParameterName)
		} else if handsParentsLeftOutMark {
			.spliced([.text("("), .value(.choice(byMember: ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName), whenSet: .member(ReservedName.mockEnteredLeavingOutMemberName, of: noneEntered), otherwise: noneEntered)), .text(")")])
		} else {
			noneEntered
		}
		let leavesOut = mockConfigurationLeavesOut(declaration, builtBy: parent, in: world)
		let mayBeEnteredLeftOut = slots.mayBeEnteredLeftOutByDeclaration[Int(declaration)]
		// A public mock's module-level configuration of a type holds members only for the places it configures, so a parent
		// with no configuration has none to read: each call hands a new one, and the place entered above, where there is one.
		// In an internal mock, a parent that takes no places and has no configuration, reached only beneath an edge the
		// configurations leave out, is handed no overrides either, so each call hands a new one there too.
		let parentHoldsNoMembers = parent != world.rootDeclaration && !slots.hasConfigurationByDeclaration[Int(parent)] && (world.mockRootNames.publicMock != nil || !takesMockEnteredPlaces(parent, in: slots))
		// No override reaches a fill of a call of another module's public mock or its tree (`insideFillClaim(of:in:filledCalls:)`):
		// a fill on a cycle of the mock, and a node of the cycle a fill builds called from outside the places, are handed a
		// new configuration. A node of the cycle called from a function that takes the places reads its field of that
		// function's configuration, as the walk does: beneath a place of the root, the node of the parent's type entered
		// nearest holds the root's overrides, and inside the fill none is entered, so the field is a new one there. So is a
		// node a declaration built only beneath a fill calls from outside the places: the places it hands are `mock()`'s own,
		// which carry no fill's leaving out.
		let isHandedByFill = world.construction(of: parent) == .fill
			|| (world.construction(of: declaration) == .fill || slots.isBuiltOnlyBeneathFillByDeclaration[Int(parent)]) && !takesMockEnteredPlaces(parent, in: slots)
		let configuration: ValuePath = if leavesOut || parentHoldsNoMembers || isHandedByFill {
			none
		} else if let local = publicMockEnteredConfigurationLocal(of: declaration, handedBy: parent, in: world, slots: slots) {
			// A parent that reads an extraction's locals has no configuration of the node: the extraction binds it.
			.read(local.local)
		} else if let local = mockEnteredConfigurationLocal(of: declaration, labeled: label, handedBy: parent, in: world, slots: slots) {
			.read(local)
		} else if mayBeEnteredLeftOut, slots.mayBeEnteredLeftOutByDeclaration[Int(parent)] {
			// The parent's own place may be entered left out, and its configuration is then one no construction beneath
			// shares: each call hands a new one, as the walk leaves each construction to its own defaults.
			.choice(
				byMember: ReservedName.mockEnteredIsLeftOutMemberName,
				of: held,
				whenSet: none,
				otherwise: .member(label, of: mockOverridesOfChildren(of: parent, in: world, slots: slots)),
			)
		} else {
			.member(label, of: mockOverridesOfChildren(of: parent, in: world, slots: slots))
		}
		// A node handed a new configuration by a fill is entered left out where it may be, as along an edge the
		// configurations leave out: no lap of a loop beneath it reads a configuration another lap stored.
		let entered: ValuePath = (leavesOut || isHandedByFill) && mayBeEnteredLeftOut ? .member(ReservedName.mockEnteredLeavingOutMemberName, of: held) : held
		let enteredArgument = mockEnteredPlacesArgument(to: declaration, handing: configuration, ownFieldLeftOut: leavesOut || parentHoldsNoMembers, from: entered, in: world, slots: slots)
		// The node is handed, after the places, each field its construction passes to a `@Sendable` `@autoclosure`
		// (`handsSendableAutoclosureFieldsToItsFunction(_:in:)`), read of the configuration it reads: the one this call
		// hands, or, for a node that holds a slot of its own among the places, the one the places it is handed hold, which
		// may be the configuration of the place of its type entered above.
		let configurationRead: ValuePath = mockEnteredSlot(of: declaration, in: slots) == nil
			? configuration
			: .member(ReservedName.mockEnteredConfigurationMemberName, of: enteredArgument.value)
		let fieldArguments = sendableAutoclosureFieldArguments(of: declaration, readOf: configurationRead, hasConfiguration: slots.hasConfigurationByDeclaration[Int(declaration)], staysOutsideSendableFunctions: false, in: world).map(\.argument)
		// Last, the closures that make the member calls on the structs of the route to a hole the node was entered by: a
		// function that takes the places hands on those it was handed, and a parent outside them hands those of its own
		// route (`MockRouteParameter`).
		let parentsRouteParameterNames = Set((slots.routeParametersByDeclaration[parent] ?? []).map(\.name))
		let routeArguments = (slots.routeParametersByDeclaration[declaration] ?? []).compactMap { parameter in
			(parentsRouteParameterNames.contains(parameter.name) ? .passedArgument(parameter.name) : parameter.valueByEntry[parent]).map { value in
				PassedArgument(parameterName: parameter.name, type: parameter.type, value: value, staysOutsideSendableFunctions: false)
			}
		}
		return [enteredArgument] + fieldArguments + routeArguments
	}

	/// Whether the place of `declaration`, which reads it as a plain argument (`MockEnteredSlots.readsLeftOutAsParameterByDeclaration`),
	/// was entered left out where `parent`'s body builds it, as a function that takes the places would be handed it
	/// (`mockArgumentsHanded(to:labeled:by:in:slots:)`): always along an edge the configurations leave out and from a fill;
	/// as the places `parent`'s function takes say where they may say so; as the argument `parent`'s function takes where
	/// it reads its own so; and never elsewhere, where the body holds `mock()`'s own places, with none entered.
	static func mockIsLeftOutRead(of declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> ValuePath {
		let isHandedByFill = world.construction(of: parent) == .fill || world.construction(of: declaration) == .fill && !takesMockEnteredPlaces(parent, in: slots)
		if mockConfigurationLeavesOut(declaration, builtBy: parent, in: world) || isHandedByFill {
			return .spliced([.text("true")])
		} else if slots.readsLeftOutAsParameterByDeclaration[Int(parent)] {
			return .passedArgument(ReservedName.mockIsLeftOutParameterName)
		} else if takesMockEnteredPlaces(parent, in: slots), slots.mayBeEnteredLeftOutByDeclaration[Int(parent)] {
			return .member(ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName))
		} else {
			return .spliced([.text("false")])
		}
	}

	/// `code`, a place of `declaration` built by `parent`'s body, or a sequence that ends with one, reading whether the
	/// place was entered left out as that body says (`mockIsLeftOutRead(of:builtBy:in:slots:)`): in the argument its
	/// function is handed, or, built in place, in the flag its construction tries first, which reads the first parent's.
	/// A `@Sendable` function captures none of the places entered, so a place built in one that reads the flag of the
	/// places reads it from a local its body binds just before it (`mockIsLeftOutBindingBeforeSendableFunction(_:)`).
	static func mockPlace(_ code: GeneratedCode, readingIsLeftOutOf declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> GeneratedCode {
		mockIsLeftOutBindingBeforeSendableFunction(mockPlaceResolvingIsLeftOut(code, readingIsLeftOutOf: declaration, builtBy: parent, in: world, slots: slots))
	}

	/// `code` with each place whose `@Sendable` function is handed the flag of the places its body was entered with
	/// (`mockIsLeftOutRead(of:builtBy:in:slots:)`) handing it a local instead, bound to that flag just before the place.
	private static func mockIsLeftOutBindingBeforeSendableFunction(_ code: GeneratedCode) -> GeneratedCode {
		if case let .sequence(pieces) = code.node {
			// The binding joins the places the sequence holds, which the layout reads one after another
			// (`TypeKeyBody.statementCodes(of:)`), rather than a sequence of its own inside it.
			return .sequence(pieces.flatMap { piece -> [GeneratedCode] in
				let bound = mockIsLeftOutBindingBeforeSendableFunction(piece)
				guard case .place = piece.node, case let .sequence(boundPieces) = bound.node else { return [bound] }
				return boundPieces
			})
		} else {
			let enteredIsLeftOut = ValuePath.member(ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName))
			guard case let .place(plan) = code.node,
			      case var .built(built) = plan.record,
			      built.isSendable,
			      let index = built.passedArguments.firstIndex(where: { $0.parameterName == ReservedName.mockIsLeftOutParameterName && $0.value == enteredIsLeftOut })
			else { return code }
			let name = "\(built.functionName)__isLeftOut"
			let type = built.passedArguments[index].type
			let local = PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name))
			built.passedArguments[index] = PassedArgument(parameterName: ReservedName.mockIsLeftOutParameterName, type: type, value: .read(local), staysOutsideSendableFunctions: false)
			return .sequence([
				.place(PlacePlan(code: .empty, record: .built(mockOverridesBinding(of: local, to: enteredIsLeftOut)))),
				.place(plan.with(record: .built(built))),
			])
		}
	}

	private static func mockPlaceResolvingIsLeftOut(_ code: GeneratedCode, readingIsLeftOutOf declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> GeneratedCode {
		if case let .sequence(pieces) = code.node {
			return .sequence(pieces.map { mockPlaceResolvingIsLeftOut($0, readingIsLeftOutOf: declaration, builtBy: parent, in: world, slots: slots) })
		} else {
			guard case let .place(plan) = code.node, case var .built(built) = plan.record else { return code }
			let firstParent = world.parents(of: declaration).first?.parent ?? world.rootDeclaration
			let firstParentsRead = mockIsLeftOutRead(of: declaration, builtBy: firstParent, in: world, slots: slots)
			let read = mockIsLeftOutRead(of: declaration, builtBy: parent, in: world, slots: slots)
			// A parent whose own place may be entered left out hands a new configuration there, as a call that takes the places
			// does (`mockArgumentsHanded(to:labeled:by:in:slots:)`): its own configuration would be made, and every default
			// it holds evaluated, for a place whose construction reads none of it. A deliberate gap: a node built in a
			// `@Sendable` function of its own reads a local its parent's body binds, outside the function, to the field of the
			// configuration (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`), which the
			// choice cannot read inside that function, so it keeps the field.
			let parentMayBeEnteredLeftOut = slots.mayBeEnteredLeftOutByDeclaration[Int(parent)] && !built.isSendable
			guard read != firstParentsRead || parentMayBeEnteredLeftOut else { return code }
			let configurationType = mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world)
			// The local a `@Sendable` function reads its configuration from, bound just before it in this body, which is outside
			// the function and so may read the places: it holds a new configuration where the place was entered left out.
			if parentMayBeEnteredLeftOut, !built.hasFunction, let value = built.constructionValue, built.concreteType.asSource == configurationType.asSource {
				built.constructionValue = ConstructionValue(
					value: .choice(byMember: ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName), whenSet: .emptyInitialization(configurationType), otherwise: value.value),
					resultWrapper: value.resultWrapper,
				)
			}
			built.passedArguments = built.passedArguments.map { argument in
				if argument.parameterName == ReservedName.mockIsLeftOutParameterName {
					PassedArgument(parameterName: argument.parameterName, type: argument.type, value: read, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
				} else if parentMayBeEnteredLeftOut, argument.parameterName == ReservedName.mockOverridesParameterName {
					PassedArgument(
						parameterName: argument.parameterName,
						type: argument.type,
						value: .choice(byMember: ReservedName.mockEnteredIsLeftOutMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName), whenSet: .emptyInitialization(configurationType), otherwise: argument.value),
						staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions,
					)
				} else {
					argument
				}
			}
			return .place(plan.with(record: .built(built)))
		}
	}

	/// The argument a call of the function of `declaration`, which takes the places entered, hands it: `configuration`
	/// with the places `entered`, looking the node's slot up among them where a path can close on the node, entering the
	/// nearest place of its type where only that is entered beneath it, and otherwise only handing them on.
	static func mockEnteredPlacesArgument(to declaration: DeclarationID, handing configuration: ValuePath, ownFieldLeftOut: Bool, from entered: ValuePath, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> PassedArgument {
		// A member of a loop of builders that hands the places on to a member it makes again
		// (`MockEnteredSlots.takesEnteredPlacesByDeclaration`) can be one a closure overrides, which has no configuration:
		// it takes its closure with the places.
		let configurationType: TypeDescription = if let overrides = publicMockCallEnteredOverrides(of: declaration, in: world) {
			overrides.type
		} else if !isConfigured(declaration, in: world), let property = world.property(of: declaration) {
			mockOverrideClosureType(of: declaration, builtAs: property, in: world)
		} else {
			mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world)
		}
		let value: ValuePath = if slots.readsFieldBeforeNearest, mockEnteredSlot(of: declaration, in: slots) != nil {
			// Its own field before the nearest of its type (`MockEnteredSlots.readsFieldBeforeNearest`), unless a place of a
			// slot the walk keys as this one is entered above (`MockEnteredSlots.slotsSharingWalkKeyBySlot`).
			.callHanding(
				ReservedName.mockEnteringFieldFirstFunctionName,
				of: entered,
				slot: Int(slots.slotIndexByDeclaration[Int(declaration)]),
				value: configuration,
				flags: ownFieldLeftOut ? [ReservedName.mockEnteringOwnFieldLeftOutArgumentLabel] : [],
				slots: slots.slotsSharingWalkKey(with: declaration).map { (ReservedName.mockEnteringSharingWalkKeyArgumentLabel, $0) },
			)
		} else if let slot = mockEnteredSlot(of: declaration, in: slots) {
			.callHanding(
				ReservedName.mockEnteringFunctionName,
				of: entered,
				slot: Int(slots.slotIndexByDeclaration[Int(declaration)]),
				value: configuration,
				flags: slot.nearestOfTypeSlotName == nil ? [] : [ReservedName.mockEnteringNearestOfTypeArgumentLabel],
			)
		} else if mockNearestOfTypeEntered(by: declaration, in: slots) != nil {
			.callHanding(ReservedName.mockEnteringNearestFunctionName, of: entered, slot: nil, value: configuration, flags: [])
		} else {
			.callHanding(ReservedName.mockPassingFunctionName, of: entered, slot: nil, value: configuration, flags: [])
		}
		// No call inside a `@Sendable` function hands the configuration or the places on, but where a function that takes
		// the places is `@Sendable`: the places of its group and every configuration handed with them are then `Sendable`
		// (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`).
		return PassedArgument(
			parameterName: ReservedName.mockEnteredPlacesParameterName,
			type: .simple(name: mockEnteredPlacesDeclarationForm(handedTo: declaration, in: slots).enteredTypeName, generics: [configurationType]),
			value: value,
			staysOutsideSendableFunctions: !slots.handsSendablePlaces(to: declaration),
		)
	}

	/// The local the body of `parent`'s place binds the configuration it hands `declaration`'s function to, where
	/// `declaration`, a node that takes the places entered, is built in a `@Sendable` function, or is a wrapper an actor's
	/// initializer is sent (`isWrapperSentToActor(_:in:)`), and `parent`'s body hands it none of its own places
	/// (`handsMockEnteredPlaces(from:to:in:)`); `nil` in every other body. The closure that calls the node's function is
	/// `@Sendable`, or is sent to the actor, and the overrides such a body reads are not `Sendable`: `mock()`'s own hold what
	/// the mock receives only if available, and a configuration that holds a builder taking `sending` arguments, as an
	/// actor's does, or built outside every `@Sendable` function, is not of the `Sendable` form. So the body binds the field
	/// to the local before
	/// the node's place (`mockPlace(_:record:of:builtBy:in:slots:)`), as the walk reads a `@Sendable` function's overrides
	/// into a local before it, and the closure captures the local. A body that takes the places hands a field of the
	/// configuration it was handed with them, which is `Sendable`, and an edge the configurations leave out hands an
	/// empty one.
	static func mockEnteredConfigurationLocal(of declaration: DeclarationID, labeled label: String, handedBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> PlaceRead? {
		guard isBuiltInSendableFunction(declaration, in: world) || isWrapperSentToActor(declaration, in: world), !handsMockEnteredPlaces(from: parent, to: declaration, in: slots), !mockConfigurationLeavesOut(declaration, builtBy: parent, in: world), publicMockEnteredConfigurationLocal(of: declaration, handedBy: parent, in: world, slots: slots) == nil else { return nil }
		// A call of another module's public mock binds what its function is handed in place of a configuration
		// (`publicMockCallEnteredOverrides(of:in:)`).
		let local = mockOverridesLocal(of: declaration, labeled: label, typed: publicMockCallEnteredOverrides(of: declaration, in: world)?.type ?? mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world), isConfigured: true, in: world)
		// A parent of the same label built in a `@Sendable` function reads its own override into a local of this name, which
		// the binding reads: the binding takes a name apart from it, or it would read itself.
		guard isBuiltInSendableFunction(parent, in: world), let parentProperty = world.property(of: parent), mockBoundLabel(of: parent, property: parentProperty, in: world) == label else { return local }
		let name = freshName(local.label, apartFrom: [local.label])
		return PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: local.property.typeDescription), source: .binding(label: name))
	}

	/// The place that binds the local `mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)` names to the field
	/// `parent`'s body hands `declaration`'s function, built in place before the call that reads it: in a body that takes
	/// no places, before a place of the node (`mockPlace(_:record:of:builtBy:in:slots:)`) and before a call of the per-type
	/// plan's function of a member built two ways (`callPlaceRecord`) alike. `nil` where the call reads no local.
	static func mockEnteredConfigurationBinding(of declaration: DeclarationID, labeled label: String, handedBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> BuiltPlaceRecord? {
		mockEnteredConfigurationLocal(of: declaration, labeled: label, handedBy: parent, in: world, slots: slots).map { local in
			let field = ValuePath.member(label, of: mockOverridesOfChildren(of: parent, in: world, slots: slots))
			// A parent whose place may be entered left out holds a configuration made afresh there, which no construction
			// beneath shares: the local takes a new one of the node's instead, as the call from a place that takes the
			// places hands (`mockArgumentsHanded(to:labeled:by:in:slots:)`), so that reading the field makes no
			// configuration the walk does not.
			let mayBeEnteredLeftOut = takesMockEnteredPlaces(parent, in: slots) && slots.mayBeEnteredLeftOutByDeclaration[Int(parent)] && slots.mayBeEnteredLeftOutByDeclaration[Int(declaration)]
			return mockOverridesBinding(of: local, to: mayBeEnteredLeftOut
				? .choice(
					byMember: ReservedName.mockEnteredIsLeftOutMemberName,
					of: .passedArgument(ReservedName.mockEnteredPlacesParameterName),
					whenSet: publicMockCallEnteredOverrides(of: declaration, in: world)?.none ?? .emptyInitialization(mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world)),
					otherwise: field,
				)
				: field)
		}
	}

	/// Whether the overrides `declaration`'s function is handed stay outside `@Sendable` functions, as overrides do
	/// unless they are known to be of the `Sendable` form: those of a function built beneath one that takes the places
	/// are, where a `@Sendable` function is handed the places
	/// (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`).
	static func mockOverridesStayOutsideSendableFunctions(of declaration: DeclarationID, in slots: MockEnteredSlots?) -> Bool {
		!(slots.map { $0.handsPlacesToSendableFunction && $0.isBuiltBeneathEnteredPlacesByDeclaration[Int(declaration)] } ?? false)
	}

	/// The configuration the body of `declaration`'s function reads as its own, where the function takes the places
	/// entered: the member of its one argument that holds it.
	static let mockEnteredConfiguration = ValuePath.member(ReservedName.mockEnteredConfigurationMemberName, of: .passedArgument(ReservedName.mockEnteredPlacesParameterName))

	/// The local of the extraction of a public mock's `@Sendable` function (`publicMockActorExtractionStart(of:in:)`) that
	/// holds the override closure of `declaration`, a node with another parent that `parent`, a node of the extraction,
	/// builds again in the function; `nil` for any other node, for a node its configuration overrides, and where `parent`
	/// reads its configuration of the places entered (`readsConfigurationOfEnteredPlaces(_:slots:)`), which the extraction
	/// binds whole: the node reads its override as a field of that configuration.
	static func publicMockOverrideLocalOfNodeBuiltAgain(_ declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?) -> PlaceRead? {
		guard world.mockRootNames.publicMock != nil, !world.hasExactlyOneParent(declaration), parent != world.rootDeclaration, publicMockActorExtractionStart(of: declaration, in: world) == nil, !isOverriddenByConfiguration(declaration, in: world), let start = publicMockActorExtractionStart(of: parent, in: world), !readsConfigurationOfEnteredPlaces(start, slots: slots), !readsConfigurationOfEnteredPlaces(parent, slots: slots), let labels = labelsBeneathExtractionStart(start, to: declaration, builtBy: parent, in: world) else { return nil }
		return publicMockActorLocals(of: declaration, startedBy: start, labelsBeneathStart: labels, in: world)?.builder.local
	}

	/// The local of the extraction `parent`'s body is in (`publicMockActorExtractionStart(of:in:)`) that holds the override
	/// closure of `declaration`, a node of a public mock's world built in a `@Sendable` function of its own, named along
	/// `parent`'s path from the start, as the walk's copy of the node in that body reads it; `nil` where `parent` is the
	/// root or in no extraction, where the extraction reads the configuration of the places entered, and for any other node.
	/// - Parameter isInOwnSendableFunction: Whether `declaration` must be built in a `@Sendable` function of its own; a call
	///   its parent's function writes in place reads the local of its override as well.
	static func publicMockExtractedOverrideLocal(of declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots?, isInOwnSendableFunction: Bool = true) -> PlaceRead? {
		guard world.mockRootNames.publicMock != nil, parent != world.rootDeclaration, isBuiltInSendableFunction(declaration, in: world) == isInOwnSendableFunction, let start = publicMockActorExtractionStart(of: parent, in: world), !readsConfigurationOfEnteredPlaces(start, slots: slots), let labels = labelsBeneathExtractionStart(start, to: declaration, builtBy: parent, in: world) else { return nil }
		return publicMockActorLocals(of: declaration, startedBy: start, labelsBeneathStart: labels, in: world)?.builder.local
	}

	/// A configuration of `type` made afresh, holding the defaults production's call takes: a configuration stored as an
	/// optional closure, which the records spell as text (`mockOverrideType(of:usesHandWrittenMock:isConfigured:isSendable:instantiable:)`), is `nil`, the places entered of
	/// a configuration are made afresh around its configuration initialized empty, since neither has an initializer that
	/// takes nothing, and any other configuration is initialized empty.
	static func configurationMadeAfresh(_ type: TypeDescription, handedAsPlacesEntered: Bool) -> ValuePath {
		if case let .unknown(text) = type, text.hasSuffix("?") {
			return .spliced([.text("nil")])
		}
		if handedAsPlacesEntered, case let .simple(_, generics) = type, generics.count == 1, let configuration = generics.first {
			return .spliced([.text("\(type.asSource)(\(ReservedName.mockEnteredConfigurationMemberName): \(configuration.asSource)())")])
		}
		return .emptyInitialization(type)
	}

	/// `place`, the place of `declaration` whose record is `record`, as the body of `parent`'s place holds it. One place
	/// stands for a node in every body that builds it, its record resolved for its first parent's body
	/// (`.handedToChildrenByPlacingBody`), and a function that takes the places entered is handed by each parent a
	/// field of that parent's own configuration, or none along an edge the configurations leave out, so each body's place
	/// hands its own values to the one function (`TypeKeyLayout` keeps the values of each call). A node whose function
	/// takes no places reads its override as a field of the overrides the body that places it hands its children
	/// (`mockConfigurationField(named:)`): where `parent`'s body hands other overrides than the first parent's, its place
	/// resolves the record to its own, in the value it hands the node's function, or, for a node built in place, in the
	/// closure the construction tries first. Every other place is the same in each body. A place whose body binds the
	/// configuration it hands the node's function to a local ahead of it (`bindsEnteredConfigurationAhead`) leaves that
	/// local's binding out (`mockEnteredConfigurationBinding(of:labeled:handedBy:in:slots:)`), and a place of a loop member
	/// whose level binds its override local of its own overrides with the loop's other locals (`bindsLoopOverridesLocalAhead`)
	/// leaves out its own binding of that local. A place whose record differs from
	/// the one its first parent's body places (`differsFromFirstParentsPlace`), as where it hands a loop member's function
	/// another level argument (`mockLoopLevelValue(of:placedBy:in:levels:)`), is made of its record in every body.
	static func mockPlace(_ place: GeneratedCode, record: PlaceRecord?, of declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, slots: MockEnteredSlots?, bindsEnteredConfigurationAhead: Bool, bindsLoopOverridesLocalAhead: Bool, differsFromFirstParentsPlace: Bool, isWrittenInsideFillOnly: Bool = false) -> GeneratedCode {
		let placed = mockPlaceReadingFirstParentsIsLeftOut(place, record: record, of: declaration, builtBy: parent, in: world, slots: slots, bindsEnteredConfigurationAhead: bindsEnteredConfigurationAhead, bindsLoopOverridesLocalAhead: bindsLoopOverridesLocalAhead, differsFromFirstParentsPlace: differsFromFirstParentsPlace, isWrittenInsideFillOnly: isWrittenInsideFillOnly)
		guard let slots, slots.readsLeftOutAsParameterByDeclaration[Int(declaration)] else { return placed }
		return mockPlace(placed, readingIsLeftOutOf: declaration, builtBy: parent, in: world, slots: slots)
	}

	/// `mockPlace(_:record:of:builtBy:in:slots:bindsEnteredConfigurationAhead:bindsLoopOverridesLocalAhead:differsFromFirstParentsPlace:isWrittenInsideFillOnly:)`
	/// but that a node that reads whether its place was entered left out as a plain argument reads its first parent's.
	private static func mockPlaceReadingFirstParentsIsLeftOut(_ place: GeneratedCode, record: PlaceRecord?, of declaration: DeclarationID, builtBy parent: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, slots: MockEnteredSlots?, bindsEnteredConfigurationAhead: Bool, bindsLoopOverridesLocalAhead: Bool, differsFromFirstParentsPlace: Bool, isWrittenInsideFillOnly: Bool) -> GeneratedCode {
		// A leaf the root's own tree builds too, with its override, is built as production builds it in a body only fills'
		// trees write, which no override reaches (`NodeRecords.buildsTreeRecordsMake(_:in:)`). A leaf built in a function of
		// its own that reads a default-valued parameter of its configuration is handed a configuration made afresh, whose
		// fields hold the defaults production's call takes, since no configuration around the fill's body holds its field.
		if isWrittenInsideFillOnly, world.edges(from: declaration).isEmpty, case var .built(built)? = record, !built.alternatives.isEmpty || !built.passedArguments.isEmpty {
			built.alternatives = []
			built.passedArguments = built.passedArguments.map { argument in
				PassedArgument(parameterName: argument.parameterName, type: argument.type, value: configurationMadeAfresh(argument.type, handedAsPlacesEntered: argument.parameterName == ReservedName.mockEnteredPlacesParameterName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		let overrides = mockOverridesOfChildren(of: parent, in: world, slots: slots)
		// The root reads the override of a child it names apart that another parent builds too under the name apart; the
		// node's record, which the other parent shares, reads its label (`bindsUnderLabelBesideNameApart(_:in:)`).
		// A child whose function takes the places entered is handed the field under the name apart as its place entered.
		let rootLabelApart = parent == world.rootDeclaration && bindsUnderLabelBesideNameApart(declaration, in: world) ? world.property(of: declaration).flatMap { world.rootLevelNames.nameApart(of: $0) } : nil
		if parent == world.rootDeclaration, !(slots.map { takesMockEnteredPlaces(declaration, in: $0) } ?? false), case let .built(unresolved)? = record, bindsUnderLabelBesideNameApart(declaration, in: world), let property = world.property(of: declaration), let nameApart = world.rootLevelNames.nameApart(of: property) {
			var built = unresolved.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == property.label ? .member(nameApart, of: overrides) : nil }, otherwise: overrides)
			// Where the root's scope holds the label, the root's place binds the name apart, which the root's readers and the
			// mocked type are passed (`rootPlaceKeepsNameApart(_:in:)`); only the other parent's place binds the label.
			// The place is a plan node of its own: the layout reads a node's binding from one of its places.
			if rootPlaceKeepsNameApart(declaration, in: world) {
				built.property = Property(label: nameApart, typeDescription: built.property.typeDescription)
				built.node = PlanNode()
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		guard let unresolvedRecord = record, case let .built(unresolved) = unresolvedRecord else {
			// A call written where its place is reads its member of the configuration `parent`'s body hands its children.
			// In a world with no cycle too: a call reached inside and outside a `@Sendable` function is written in each
			// parent's body, the `@Sendable` one's reading the local that function captures.
			guard let record, case let .alias(alias) = record, alias.call != nil else { return place }
			let readsOverride = world.scope(of: declaration).publicMockCall?.takesOverrides == true || alias.call?.record.alternatives.contains { $0.bindingName == ReservedName.configurationBuilderPropertyName } == true
			// A call written in place in a parent's body inside a public mock's extraction, which holds no overrides, reads its
			// member of them from the extraction's local along `parent`'s path, as 2.4.5's copy in that function reads it: the
			// first parent's body too, whose place the record was resolved for with the overrides that body lacks.
			if readsOverride, let label = world.property(of: declaration)?.label, let local = publicMockExtractedOverrideLocal(of: declaration, builtBy: parent, in: world, slots: slots, isInOwnSendableFunction: false) {
				return aliasPlace(of: alias.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == label ? .read(local) : nil }, otherwise: overrides))
			}
			guard overrides != mockOverridesOfChildren(of: world.parents(of: declaration).first?.parent ?? world.rootDeclaration, in: world, slots: slots) else { return place }
			let call = aliasPlace(of: alias.resolvingHandedToChildrenByPlacingBody(to: overrides))
			// A call built in a `@Sendable` function of its own reads its override from a local each body that writes it
			// binds just before it, of that body's overrides, as a node built so does below: the function a body nests reads
			// the local of the nearest body, never the first parent's.
			// A public mock's body inside an extraction holds no overrides, only the extraction's locals, which hold the
			// call's override along `parent`'s path (`publicMockActorLocals(of:startedBy:labelsBeneathStart:in:)`).
			// A call that takes no overrides and has no override closure reads no local (`isCallNothingConfigures(_:in:)`).
			guard readsOverride, isBuiltInSendableFunction(declaration, in: world), var binding = mockOverridesBindingPlace(of: declaration, record: record, in: world, slots: slots, hasConfigurationByDeclaration: slots?.hasConfigurationByDeclaration) else { return call }
			if let local = publicMockExtractedOverrideLocal(of: declaration, builtBy: parent, in: world, slots: slots) {
				binding.constructionValue = ConstructionValue(value: .read(local), resultWrapper: binding.constructionValue?.resultWrapper)
			} else {
				binding = binding.resolvingHandedToChildrenByPlacingBody(to: overrides)
			}
			return .sequence([.place(PlacePlan(code: .empty, record: .built(binding))), call])
		}
		// A node with another parent that a public mock's `@Sendable` function builds again, beneath the start of the
		// function's extraction, is written again there, reading its override from a local of that extraction named along
		// the path from the start, as the walk's copy inside the function reads it: the function cannot read the
		// configuration its first parent's body hands it, which is not `Sendable`.
		// A configured node each parent builds in an extraction of its own is handed, by each, that extraction's locals.
		if let locals = publicMockExtractionLocals(handedBy: parent, to: declaration, in: world, slots: slots) {
			var built = unresolved.resolvingHandedToChildrenByPlacingBody(to: overrides)
			built.passedArguments = zip(built.passedArguments, [locals.builder] + locals.fields + locals.leaves.flatMap { $0.arguments.map(\.local) }).map { argument, local in
				PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .read(local.local), staysOutsideSendableFunctions: false)
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		// The root's body, or a plain parent's outside every extraction, hands such a node the members of the configuration
		// it holds (`handsMembersOfOwnConfiguration(_:in:)`). A node built in a `@Sendable` wrapper, or in a wrapper an
		// actor's initializer is sent, reads them in the wrapper's closure, which cannot capture the configuration, which is
		// not `Sendable`: the body binds each member to a local before it, as the node's first parent's body binds those it
		// hands its function (`publicMockSendableLocals(of:labeled:in:)`).
		if handsMembersOfOwnConfiguration(parent, in: world), let values = publicMockRootHandedFields(to: declaration, in: world, overrides: overrides) {
			var built = unresolved.resolvingHandedToChildrenByPlacingBody(to: overrides)
			// A node built in a `@Sendable` function of its own, in a `@Sendable` wrapper, or in a wrapper an actor's initializer
			// is sent, is called inside a function that cannot capture the configuration. A member the node's own locals leave
			// out, as a member of a child's configuration, is named along the node's label as 2.4.5 names it, apart from the
			// node's own field of the same name.
			guard isBuiltInSendableFunction(declaration, in: world) || built.isSendable || isWrapperSentToActor(declaration, in: world), let label = world.property(of: declaration)?.label else {
				built.passedArguments = zip(built.passedArguments, values).map { argument, value in
					PassedArgument(parameterName: argument.parameterName, type: argument.type, value: value, staysOutsideSendableFunctions: false)
				}
				return .place(PlacePlan(code: .empty, record: .built(built)))
			}
			let ownLocals = publicMockSendableLocals(of: declaration, labeled: label, in: world)
			let functionName = ScopeGenerator.functionName(toBuildPropertyNamed: label)
			var bindings = [GeneratedCode]()
			built.passedArguments = zip(built.passedArguments, values).map { argument, value in
				let local = ownLocals.first { $0.member == argument.parameterName }?.local ?? {
					let name = "\(functionName)__\(label)_\(argument.parameterName)".spelledAsJoinedIdentifier
					return PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: argument.type.strippingEscaping), source: .binding(label: name))
				}()
				bindings.append(.place(PlacePlan(code: .empty, record: .built(mockOverridesBinding(of: local, to: value)))))
				return PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .read(local), staysOutsideSendableFunctions: false)
			}
			return .sequence(bindings + [.place(PlacePlan(code: .empty, record: .built(built)))])
		}
		// A node built in a `@Sendable` function of its own whose one function takes its override closure is handed, by a
		// parent in a public mock's extraction, which holds no overrides, the extraction's local for its path.
		if !isOverriddenByConfiguration(declaration, in: world), unresolved.passedArguments.contains(where: { $0.parameterName == ReservedName.mockOverridesParameterName }), let local = publicMockExtractedOverrideLocal(of: declaration, builtBy: parent, in: world, slots: slots) {
			var built = unresolved.resolvingHandedToChildrenByPlacingBody(to: overrides)
			built.passedArguments = built.passedArguments.map { argument in
				argument.parameterName == ReservedName.mockOverridesParameterName
					? PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .read(local), staysOutsideSendableFunctions: false)
					: argument
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		if let local = publicMockOverrideLocalOfNodeBuiltAgain(declaration, builtBy: parent, in: world, slots: slots) {
			let label = world.property(of: declaration)?.label
			// A call of another module's public mock whose parents hold its overrides in both forms reads them made by the
			// `@Sendable` closure that local holds.
			var built = callReadingOverrides(of: unresolved.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == label ? .read(local) : nil }, otherwise: overrides), declaration: declaration, placedBy: parent, in: world)
			// A node built in a `@Sendable` function of its own reads its override from the local its parent's body binds
			// before it (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`), which a body inside
			// the extraction binds none of: it reads the local of its parent's own path.
			let ownLocal = mockOverridesLocal(of: declaration, labeled: built.property.label, typed: local.property.typeDescription, isConfigured: false, in: world).label
			built.passedArguments = built.passedArguments.map { argument in
				guard case let .read(read) = argument.value, read.label == ownLocal else { return argument }
				return PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .read(local), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		// A node that builds a child, built both by a parent reading an extraction's locals and by one that reads its
		// configuration of the places, is handed by the first the local of its configuration that extraction binds whole.
		if let slots, !takesMockEnteredPlaces(declaration, in: slots), let local = publicMockEnteredConfigurationLocal(of: declaration, handedBy: parent, in: world, slots: slots) {
			let label = world.property(of: declaration)?.label
			let built = unresolved.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == label ? .read(local.local) : nil }, otherwise: overrides)
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		// A node that builds a child, which more than one parent builds inside one extraction, is handed by each the local of
		// its configuration that extraction binds whole along that parent's path.
		if let local = publicMockSharedConfigurationLocal(of: declaration, handedBy: parent, in: world, slots: slots) {
			let label = world.property(of: declaration)?.label
			let built = unresolved.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == label ? .read(local.local) : nil }, otherwise: overrides)
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		// A call of another module's public mock reads its overrides in the form `parent`'s configuration holds them.
		var built = callReadingOverrides(of: unresolved.resolvingHandedToChildrenByPlacingBody(to: overrides), declaration: declaration, placedBy: parent, in: world)
		let firstParent = world.parents(of: declaration).first?.parent ?? world.rootDeclaration
		// In a world with no cycle, only a child of a `@Sendable` function with another parent
		// (`isSharedChildOfSendableFunction(_:in:)`) reads other overrides in another body than its first parent's: the
		// local the `@Sendable` function captures. A node built in a `@Sendable` function of its own reads its override
		// from a local each body that builds it binds just before it, of that body's overrides, two parents of one type
		// included, whose one function binds it of the overrides it is handed (`mockSendableRefusals(of:in:filledCalls:)`).
		guard let slots else {
			guard overrides != mockOverridesOfChildren(of: firstParent, in: world, slots: nil) || differsFromFirstParentsPlace else { return place }
			let builtPlace = GeneratedCode.place(PlacePlan(code: .empty, record: .built(built)))
			// A member of a loop of builders has its local bound before its loop's first member (`mockLoopOverridesBindings`).
			guard overrides != mockOverridesOfChildren(of: firstParent, in: world, slots: nil), isBuiltInSendableFunction(declaration, in: world), !((world as? TypeFactsGraph).map { isMockLoopMember(declaration, in: $0) } ?? false) else { return builtPlace }
			let bindings = publicMockSendableBindingPlaces(of: declaration, record: unresolvedRecord, in: world, slots: nil, sendableAutoclosureExtractionStartByDeclaration: nil)
				?? mockOverridesBindingPlace(of: declaration, record: unresolvedRecord, in: world, slots: nil, hasConfigurationByDeclaration: nil).map { [$0] }
				?? []
			// A body inside an extraction reads the fields of the node's configuration the extraction binds whole along its path.
			if let local = publicMockSendableConfigurationLocal(of: declaration, handedBy: parent, in: world), let label = world.property(of: declaration)?.label {
				return .sequence(bindings.map { .place(PlacePlan(code: .empty, record: .built($0.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == label ? .read(local.local) : nil }, otherwise: overrides)))) } + [builtPlace])
			} else {
				return bindings.isEmpty ? builtPlace : .sequence(bindings.map { .place(PlacePlan(code: .empty, record: .built($0.resolvingHandedToChildrenByPlacingBody(to: overrides)))) } + [builtPlace])
			}
		}
		// A node that takes whether its place was entered left out as a plain argument takes its configuration beside it as a
		// value, not an optional (`MockEnteredSlots.readsLeftOutAsParameterByDeclaration`). Built by a body that holds no
		// configuration, it is handed a new one, which holds no override, as the walk builds the node there with none.
		if parent != world.rootDeclaration, built.hasFunction, !built.target.isPublicMockCall, slots.readsLeftOutAsParameterByDeclaration[Int(declaration)], !slots.hasConfigurationByDeclaration[Int(parent)], !takesMockEnteredPlaces(parent, in: slots) {
			let noOverride = ValuePath.emptyInitialization(mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world))
			built.passedArguments = built.passedArguments.map { argument in
				argument.parameterName == ReservedName.mockOverridesParameterName
					? PassedArgument(parameterName: argument.parameterName, type: argument.type, value: noOverride, staysOutsideSendableFunctions: false)
					: argument
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		}
		if built.target.isPublicMockCall, !built.hasFunction, !slots.hasConfigurationByDeclaration[Int(parent)] {
			// A call of another module's public mock built in the body of a place that has no configuration, as beneath an
			// edge the configurations leave out alone, reads no field of the configuration that body was handed: the walk
			// calls the mock with no override there (`MockLowering.Walk.publicMockCallNode`). That holds for a call that
			// takes the places too: reading the field would make the body's configuration afresh, evaluating defaults no
			// construction keeps.
			return .place(PlacePlan(code: .empty, record: .built(built.callingPublicMockWithNoOverride)))
		} else if takesMockEnteredPlaces(declaration, in: slots) {
			let label = rootLabelApart ?? built.property.label
			let handed = mockCallArguments(to: declaration, labeled: label, from: .body(of: parent, slots: slots), bodyValues: built.callCycleArguments, in: world).passed
			built.passedArguments = handed + built.passedArguments.dropFirst(handed.count)
			// A body that takes no places binds the configuration it hands a `@Sendable` function to a local before it.
			guard !bindsEnteredConfigurationAhead, let binding = mockEnteredConfigurationBinding(of: declaration, labeled: label, handedBy: parent, in: world, slots: slots) else {
				return .place(PlacePlan(code: .empty, record: .built(built)))
			}
			return .sequence([.place(PlacePlan(code: .empty, record: .built(binding))), .place(PlacePlan(code: .empty, record: .built(built)))])
		} else if parent != world.rootDeclaration, !slots.hasConfigurationByDeclaration[Int(parent)], !built.target.isPublicMockCall, !isOverriddenByConfiguration(declaration, in: world), world.mockRootNames.publicMock != nil || !takesMockEnteredPlaces(parent, in: slots) {
			// A node a closure overrides, built beneath a place that has no configuration, is built with no override there, as
			// the walk builds it. A public mock's module-level configuration of a type holds no such override. In any mock the
			// edge the configurations leave out (chosen by the types' names) can leave one parent of a shared node without a
			// configuration while another parent has one: where the node's one function is also called by a body that has a
			// configuration, the function keeps reading the override it takes, and this body hands it `nil`. In an
			// internal mock, a parent whose body takes the places entered is left to the branches below: it reads the field of
			// the configuration it was handed, made afresh where no configuration reaches it, which holds no override.
			if built.hasFunction, world.parents(of: declaration).contains(where: { $0.parent == world.rootDeclaration || slots.hasConfigurationByDeclaration[Int($0.parent)] }) {
				built.passedArguments = built.passedArguments.map { argument in
					argument.parameterName == ReservedName.mockOverridesParameterName
						? PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .spliced([.text("nil")]), staysOutsideSendableFunctions: false)
						: argument
				}
			} else {
				built.alternatives = []
			}
			return .place(PlacePlan(code: .empty, record: .built(built)))
		} else if parent != world.rootDeclaration, !slots.hasConfigurationByDeclaration[Int(parent)], slots.hasConfigurationByDeclaration[Int(declaration)], !built.target.isPublicMockCall, world.mockRootNames.publicMock == nil, !takesMockEnteredPlaces(parent, in: slots) {
			// A configured node with another parent that has a configuration, built beneath a place that has none, as beneath
			// an edge the configurations leave out alone, reads its field of no configuration this body holds: the body hands
			// it a new one, which holds no override, as the walk builds the node there with none.
			let label = built.property.label
			let configuredAfresh = ValuePath.emptyInitialization(mockConfigurationType(of: world.scope(of: declaration).instantiable, in: world))
			built = callReadingOverrides(of: unresolved.resolvingHandedToChildrenByPlacingBody(readingMember: { $0 == label ? configuredAfresh : nil }, otherwise: overrides), declaration: declaration, placedBy: parent, in: world)
			return .place(PlacePlan(code: .empty, record: .built(built)))
		} else if takesMockEnteredPlaces(parent, in: slots), slots.mayBeEnteredLeftOutByDeclaration[Int(parent)], !isConfigured(declaration, in: world) {
			// A node a closure overrides, built in the body of a place that may be entered along an edge the configurations
			// leave out, is built there as the walk builds it, with no override: reading its field would make that body's
			// configuration afresh and evaluate defaults no construction keeps. So the body reads `nil` where the place was
			// entered so: in the argument it hands the node's function, or in the closure a node built in place tries first.
			let unlessEnteredLeftOut = { (value: ValuePath, leftOut: ValuePath) in
				ValuePath.choice(
					byMember: ReservedName.mockEnteredIsLeftOutMemberName,
					of: .passedArgument(ReservedName.mockEnteredPlacesParameterName),
					whenSet: leftOut,
					otherwise: value,
				)
			}
			let literalNil = ValuePath.spliced([.text("nil")])
			// A node built in a `@Sendable` function reads its override from a local its parent's body binds just before it
			// (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`), outside the function: that
			// local reads `nil` where the place was entered so, and the function reads the local.
			if case let .sequence(parts) = place.node, parts.count == 2, case let .place(bindingPlan)? = parts.first?.node, case let .built(placedBinding) = bindingPlan.record, let record, let binding = mockOverridesBindingPlace(of: declaration, record: record, in: world, slots: slots, hasConfigurationByDeclaration: slots.hasConfigurationByDeclaration), binding.functionName == placedBinding.functionName, case var readUnlessEnteredLeftOut = binding.resolvingHandedToChildrenByPlacingBody(to: overrides), let value = readUnlessEnteredLeftOut.constructionValue {
				readUnlessEnteredLeftOut.constructionValue = ConstructionValue(value: unlessEnteredLeftOut(value.value, literalNil), resultWrapper: value.resultWrapper)
				return .sequence([.place(PlacePlan(code: .empty, record: .built(readUnlessEnteredLeftOut))), .place(PlacePlan(code: .empty, record: .built(built)))])
			} else if built.hasFunction {
				// A parent's configuration of the `Sendable` form holds the override `@Sendable`, which a choice with a bare
				// `nil` cannot hand a parameter that is not: Swift 6.2 finds the expression's type ambiguous ("type of
				// expression is ambiguous without a type annotation"). There the `nil` takes the parameter's type.
				let parentHoldsSendableOverrides = !built.isSendable && world.mockRootNames.sendableConfigurationTypeNames.contains(world.scope(of: parent).instantiable.concreteInstantiable.asSource)
				built.passedArguments = built.passedArguments.map { argument in
					// A loop member's local, bound with the loop's other locals ahead of its `@Sendable` function or of the closure
					// sent to an actor's initializer, reads `nil` there itself, as neither can capture the places.
					argument.parameterName == ReservedName.mockOverridesParameterName && !bindsLoopOverridesLocalAhead
						? PassedArgument(
							parameterName: argument.parameterName,
							type: argument.type,
							value: unlessEnteredLeftOut(argument.value, parentHoldsSendableOverrides ? .spliced([.text("(nil as \(argument.type.asSource))")]) : literalNil),
							staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions,
						)
						: argument
				}
			} else {
				built.alternatives = built.alternatives.map { alternative in
					var read = ConstructionAlternative(
						closure: unlessEnteredLeftOut(alternative.closure, literalNil),
						bindingName: alternative.bindingName,
						requiresAbsent: alternative.requiresAbsent,
						use: alternative.use,
						resultWrapper: alternative.resultWrapper,
					)
					read.positionsCalledWithArgumentAsRead = alternative.positionsCalledWithArgumentAsRead
					read.argumentsMadeOfOtherArguments = alternative.argumentsMadeOfOtherArguments
					return read
				}
			}
		} else {
			let readsOtherOverrides = overrides != mockOverridesOfChildren(of: firstParent, in: world, slots: slots)
			guard readsOtherOverrides || differsFromFirstParentsPlace else { return place }
			// A node built in a `@Sendable` function reads its override from a local each body that builds it binds just
			// before it, of that body's overrides: a parent on a cycle binds it of the configuration it is handed with the
			// places entered.
			if readsOtherOverrides, !bindsLoopOverridesLocalAhead, isBuiltInSendableFunction(declaration, in: world), let binding = mockOverridesBindingPlace(of: declaration, record: unresolvedRecord, in: world, slots: slots, hasConfigurationByDeclaration: slots.hasConfigurationByDeclaration) {
				return .sequence([.place(PlacePlan(code: .empty, record: .built(binding.resolvingHandedToChildrenByPlacingBody(to: overrides)))), .place(PlacePlan(code: .empty, record: .built(built)))])
			}
		}
		return .place(PlacePlan(code: .empty, record: .built(built)))
	}

	/// The types of the configurations the functions of `world`, a mock root's, that take the places entered are handed,
	/// where an actor the mock builds with its initializer is sent a value such a function builds, or a `@Sendable`
	/// function takes the places or hands them on (`MockEnteredSlots.handsPlacesToSendableFunction`); `nil` where neither
	/// is so.
	///
	/// A value a function builds of an argument that is not `Sendable` cannot be sent, and the closure that calls a
	/// `@Sendable` function captures the places it hands, so there `mock()` declares the places in their `Sendable` form
	/// (`MockEnteredSlot.mockEnteredPlacesDeclaration(form:entersNearest:passes:leavesOut:slotCount:)`), which holds only configurations
	/// of the `Sendable` form: the root's lowering, which knows which types take that form, refuses the world where one
	/// of these does not, as `mockActor` where an actor is sent the value and otherwise as `sendable`
	/// (`ScopeGenerator.nodeRecordsMockStatements(of:world:levelNames:rootBindings:sendableConfigurationTypeNames:outerDeclarations:handWrittenMockDefaultParameters:cleanWorld:prelaidRows:ownHome:declaresEnteredPlacesInModule:mockRootHoles:)`).
	/// The walk builds such a value of what the actor's own function captures, and reads a `@Sendable` function's
	/// overrides into a local before it.
	///
	/// Where a `@Sendable` function takes the places, each function it calls is `@Sendable` too, and so on down: a
	/// function built beneath one that takes the places is then handed a field of a configuration handed with them
	/// (`mockOverridesStayOutsideSendableFunctions(of:in:)`). That field is of the `Sendable` form too: a type whose
	/// configuration takes that form is built inside a `@Sendable` function somewhere in a mock's tree, and so is every
	/// type it configures beneath it there (`TypeFactsSendableConfigurations`), so only the
	/// types handed the places are listed.
	///
	/// Where only some groups of the functions that take the places build a value an actor is sent, or hold a function
	/// built inside a `@Sendable` one, only those groups take the `Sendable` places, declared beside the plain places of
	/// the others (`MockEnteredSlots.isHandedSendablePlacesBesidePlainByDeclaration`), and only their types are listed: a
	/// cycle outside every `@Sendable` function, above one on another cycle, keeps its plain configurations.
	static func mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, slots: MockEnteredSlots) -> MockConfigurationTypeNamesThatMustBeSendable? {
		let declaresPlainPlacesBeside = !slots.isHandedSendablePlacesBesidePlainByDeclaration.isEmpty
		let declarationsHandedPlaces = (1..<Int32(world.declarationCount)).filter { takesMockEnteredPlaces($0, in: slots) && (!declaresPlainPlacesBeside || slots.isHandedSendablePlacesBesidePlainByDeclaration[Int($0)]) }
		let actorIsSentValue = declarationsHandedPlaces.contains { declaration in
			world.parents(of: declaration).contains { isActorBuiltWithInitializer($0.parent, in: world) }
		}
		guard actorIsSentValue || slots.handsPlacesToSendableFunction else { return nil }
		return MockConfigurationTypeNamesThatMustBeSendable(
			// A hole's fill reads no configuration: the fill's call leaves each default-valued parameter to its default. A call
			// of another module's public mock is handed its override with the places in the `Sendable` form where its parent's
			// configuration holds it so (`publicMockCallEnteredOverrides(of:in:)`), not a configuration of this module.
			typeNames: Set(declarationsHandedPlaces.filter { isConfigured($0, in: world) && world.construction(of: $0) != .fill && !handsPublicMockCallOverridesOfSendableForm($0, in: world) }.map { world.scope(of: $0).instantiable.concreteInstantiable.asSource }),
			refusalWhereOneIsNot: actorIsSentValue ? .mockActor : .sendable,
			declaresPlainPlacesBeside: declaresPlainPlacesBeside,
		)
	}

	/// Whether `declaration` is a call of another module's public mock whose function is handed its override with the places
	/// entered in the `Sendable` form (`publicMockCallEnteredOverrides(of:in:)`).
	static func handsPublicMockCallOverridesOfSendableForm(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		world.construction(of: declaration) == .publicMockCall && (isBuiltInSendableFunction(declaration, in: world) || callReadsOverridesOfSendableForm(declaration, in: world) == true)
	}

	/// The configurations a mock's functions are handed with the places entered, where the places must be `Sendable`
	/// (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`).
	struct MockConfigurationTypeNamesThatMustBeSendable: Sendable {
		/// The concrete type of each function handed the places.
		let typeNames: Set<String>
		/// The kind the world is refused as where one of the types' configurations is not of the `Sendable` form.
		let refusalWhereOneIsNot: NodeRecordRefusal
		/// Whether `mock()` declares the `Sendable` places beside plain places of its other cycles
		/// (`MockEnteredPlacesDeclarationForm.sendableBesidePlain`).
		let declaresPlainPlacesBeside: Bool

		/// The forms `mock()` declares the places in, in the order it declares them.
		var placesDeclarationForms: [MockEnteredPlacesDeclarationForm] {
			declaresPlainPlacesBeside ? [.plain, .sendableBesidePlain] : [.sendable]
		}

		/// The kind the world is refused as, or none where every type's configuration is among
		/// `sendableConfigurationTypeNames`.
		func refusal(whereConfigurationsOfSendableFormAre sendableConfigurationTypeNames: Set<String>) -> NodeRecordRefusal? {
			typeNames.isSubset(of: sendableConfigurationTypeNames) ? nil : refusalWhereOneIsNot
		}
	}
}
