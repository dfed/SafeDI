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

/// The scope builders a mock world's places carry, where one type of its cycles owns a hole
/// (`MockEnteredSlot.mockEnteredCarriersDeclaration()`).
///
/// A place of a cycle's member carries the builder of its type's level, which 2.4.5 binds in the function it declares
/// for the place, and a lap that closes on the place reads it there. A slot is one label and declared type, built by one
/// concrete type, so the level a place carries follows from its slot: each concrete type that carries one carries the
/// level of the type, whichever call enters it. A call hands the call of the member its edge binds
/// (`SeamHoles.valuesBindings(onEdgeFrom:to:)`), or, where its edge binds none, the member of its callee's case on its
/// own level; a new place makes it the first time a function reads it, and a place entered before keeps its own. A function
/// reads its own place's under the names its body reads the level by.
struct MockCarriedPayloads {
	/// The level each concrete type's places carry.
	var typeByConcreteType: [TypeDescription: TypeDescription]
	/// The names a variant's function binds its place's carriers under: those its callers bind the level under, and those
	/// its own calls read it by.
	var namesByVariant: [VariantID: [String]]
	/// The mock's own builder, by name and type, which the root's calls read their levels of.
	let rootLevel: (name: String, type: TypeDescription)?
	let rootVariant: VariantID

	/// The concrete type of `declaration`, whose places carry a level where it is a key of `typeByConcreteType`.
	static func concreteType(of declaration: DeclarationID, in world: some NodeRecordSources) -> TypeDescription {
		world.scope(of: declaration).instantiable.concreteInstantiable
	}

	/// The level `declaration`'s places carry; `nil` where they carry none.
	func carriersType(of declaration: DeclarationID, in world: some NodeRecordSources) -> TypeDescription? {
		typeByConcreteType[Self.concreteType(of: declaration, in: world)]
	}

	/// The argument that enters the place of a call of a type that carries a level, from `entered`, the argument the call
	/// would hand without carriers (`NodeRecords.mockEnteredPlacesArgument`): its places, slot, configuration and flags
	/// kept, and its type the struct a function of
	/// a carrying type takes. `carriers` is the call of the level's member that makes them, which the place makes only
	/// where a function reads them (`carriersBindings(of:)`). `nil` where `entered` is not a plain call that enters a
	/// place, which no carrying world hands.
	static func carrying(_ entered: PassedArgument, carriers: ValuePath, carriersType: TypeDescription) -> PassedArgument? {
		guard case let .spliced(segments) = entered.value, segments.count == 4,
		      case let .value(places) = segments.first,
		      case let .text(opening) = segments[1],
		      case let .value(handed) = segments[2],
		      case let .text(closing) = segments[3],
		      case let .simple(_, generics) = entered.type, generics.count == 1, let configurationType = generics.first
		else { return nil }
		let enteringOpening = ".\(ReservedName.mockEnteringFunctionName)("
		guard opening.utf8.starts(with: enteringOpening.utf8) else { return nil }
		let slot = ", " + String(opening.dropFirst(enteringOpening.count))
		// `closing` is the flags the call hands after the configuration, then `)`, so the carriers go before it.
		return PassedArgument(
			parameterName: entered.parameterName,
			type: .simple(name: ReservedName.mockEnteredCarryingTypeName, generics: [configurationType, carriersType]),
			value: .spliced([
				.text("\(ReservedName.mockCarryingNamespaceName).\(ReservedName.mockEnteringFunctionName)("),
				.value(.member("top", of: places)),
				.text(slot),
				.value(handed),
				.text(", \(ReservedName.mockEnteredCarriersMemberName): "),
				.value(carriers),
				.text(closing),
			]),
			staysOutsideSendableFunctions: entered.staysOutsideSendableFunctions,
		)
	}

	/// The binding a call of `callee` from `caller`'s function makes its carriers by where its edge binds none, which 2.4.5
	/// binds on no route through the call, as nothing beneath reads it there: the member of the callee's case on the caller's
	/// own level, which the place makes only if a function reads it. `nil` where the caller carries no level, or its level has
	/// no member for the callee that makes the callee's level.
	func unboundCarriers(of callee: VariantID, from caller: VariantID, in world: some NodeRecordSources, seamHoles: SeamHoles) -> SeamHoles.ValuesBinding? {
		let declaration = world.declaration(of: callee)
		guard let parent = level(of: caller, in: world), let label = world.property(of: declaration)?.label else { return nil }
		return seamHoles.valuesBinding(onLevel: parent.type, caseName: label, parentName: parent.name, bindingName: label)
	}

	/// The level `variant`'s function reads, by a name its body reads it under, and its type: the mock's builder for the
	/// root. `nil` where it carries none.
	func level(of variant: VariantID, in world: some NodeRecordSources) -> (name: String, type: TypeDescription)? {
		guard variant != rootVariant else { return rootLevel }
		guard let type = carriersType(of: world.declaration(of: variant), in: world), let name = namesByVariant[variant]?.first else { return nil }
		return (name, type)
	}

	/// `arguments`, the arguments a function of `variant` takes, with the places it is handed typed as the places a call
	/// of its type hands with their carriers (`carrying(_:carriers:carriersType:)`); as given where its type carries none.
	func carryingParameters(_ arguments: [PassedArgument], of variant: VariantID, in world: some NodeRecordSources) -> [PassedArgument] {
		guard let type = carriersType(of: world.declaration(of: variant), in: world) else { return arguments }
		return arguments.map { argument in
			guard argument.parameterName == ReservedName.mockEnteredPlacesParameterName, case let .simple(_, generics) = argument.type, generics.count == 1, let configurationType = generics.first else { return argument }
			return PassedArgument(parameterName: argument.parameterName, type: .simple(name: ReservedName.mockEnteredCarryingTypeName, generics: [configurationType, type]), value: argument.value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		}
	}

	/// The call `binding` binds, as a value: the member of its case called on the struct it is called on, handed its values.
	static func carriersValue(of binding: SeamHoles.ValuesBinding, readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>) -> ValuePath? {
		// The struct the member is called on is the caller's own level, which its function reads at its top
		// (`carriersBindings(of:in:)`), or the mock's builder, which its whole body is handed: spelled by name, as no
		// statement of the body declares it. Each value is a read of the body.
		let reads = binding.reads(readingInstancesOf: lazilyInstantiatedInstanceProperties)
		guard reads.first?.label == binding.memberCall.parentName else { return nil }
		// A level no route names is read from the place itself, under no name of the body's, so it cannot hide a builder
		// function of the same spelling.
		let parent = binding.memberCall.parentName == ReservedName.mockCarriersLocalName ? "\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredCarriersMemberName)" : binding.memberCall.parentName
		var segments: [ValueSegment] = [.text("\(parent).\(binding.memberCall.caseName)(\(binding.type.asSource)(")]
		for (index, read) in reads.dropFirst().enumerated() {
			segments.append(.text("\(index == 0 ? "" : ", ")\(read.argumentLabel.spelledAsArgumentLabel): "))
			segments.append(.value(.read(read)))
		}
		segments.append(.text("))"))
		return .spliced(segments)
	}

	/// The places at the top of a carrying variant's function that read its place's carriers under each name its body
	/// reads the level by.
	func carriersBindings(of variant: VariantID, in world: some NodeRecordSources) -> [GeneratedCode] {
		guard let type = carriersType(of: world.declaration(of: variant), in: world) else { return [] }
		return (namesByVariant[variant] ?? []).filter { $0 != ReservedName.mockCarriersLocalName }.map { name in
			// Read, not bound: a place makes its carriers where a function first reads them, as a route that reaches a hole
			// beneath makes the struct, and never where none does.
			let text = "var \(name): \(type.asSource) { \(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredCarriersMemberName) }"
			return .place(PlacePlan(code: .text("\(text)\n"), record: .alias(AliasPlaceRecord(property: Property(label: name, typeDescription: .simple(name: name)), fulfillingProperty: nil, text: text, reads: []))))
		}
	}
}

extension NodeRecords {
	/// The levels a mock world's places carry (`MockCarriedPayloads`); `nil` where its calls keep passing payloads: a world
	/// that is no mock's, binds no payload, or is built one way; one where more than one type owns a hole; one whose places
	/// take a form other than the plain one; and one where a call into a cycle's function binds anything but one member's
	/// level, or binds none for a type whose other calls bind one.
	static func carriedPayloads(
		isBuiltTwoWays: Bool,
		bindsHolesPayloads: Bool,
		hoistsLoopMembers: Bool,
		kinds: [NodeRecordKind],
		entries: [[BodyEntry]],
		cycleVariants: [VariantID],
		cycleVariantIndex: [Int?],
		edgeBindings: (BodyEntry, VariantID) -> [SeamHoles.ValuesBinding],
		slots: MockEnteredSlots?,
		seamHoles: SeamHoles?,
		rootVariant: VariantID,
		in world: some NodeRecordSources & NodeRecordVariantCount,
	) -> MockCarriedPayloads? {
		guard isBuiltTwoWays, bindsHolesPayloads, !hoistsLoopMembers, world.isMockWorld, let slots, let seamHoles else { return nil }
		let use = slots.use
		// A place entered as the nearest of its type is entered by a function outside the cycle's, whose places carry nothing,
		// so a lap that looks for it by type would miss it.
		guard !use.passes, !use.leavesOut, !use.readsFieldBeforeNearest, !use.sharesWalkKeys, !use.entersNearest else { return nil }
		// A call of another module's seam or public mock may fill a place whose loop of builders calls the cycle's functions
		// (`cycleVariantsMadeBefore`), which would then have to hand carriers too: such a world keeps the payloads its calls pass.
		GenerationWork.record(kinds.count, by: .carryingHoleBuildersOnEnteredPlaces)
		guard !kinds.contains(where: { $0 == .seamCall || $0 == .publicMockCall }) else { return nil }
		var owners = Set<TypeDescription>()
		for declaration in kinds.indices where kinds[declaration] == .seamHole {
			for parent in world.parents(of: DeclarationID(declaration)) {
				GenerationWork.record(1, by: .carryingHoleBuildersOnEnteredPlaces)
				owners.insert(MockCarriedPayloads.concreteType(of: parent.parent, in: world))
			}
		}
		guard owners.count == 1 else { return nil }
		var typeByConcreteType = [TypeDescription: TypeDescription]()
		var namesByVariant = [VariantID: [String]]()
		var rootLevel: (name: String, type: TypeDescription)?
		func name(_ name: String, readBy variant: VariantID) {
			if !namesByVariant[variant, default: []].contains(name) {
				namesByVariant[variant, default: []].append(name)
			}
		}
		// Each call whose edge binds nothing, by its caller, which makes the callee's level from its own once the caller's
		// is known.
		var unboundCallsByCaller = [VariantID: [VariantID]]()
		var calls = [(caller: VariantID, callee: VariantID, isBound: Bool)]()
		// The position of each dependency of a body's type among those it declares, by label: found once per body, the first
		// time one of its calls binds a builder.
		var declaredIndexByLabelOfBody = [VariantID: [String: Int]]()
		func declaredIndexByLabel(ofBody body: VariantID) -> [String: Int] {
			if let found = declaredIndexByLabelOfBody[body] {
				return found
			}
			let dependencies = world.scope(of: world.declaration(of: body)).instantiable.dependencies
			GenerationWork.record(dependencies.count, by: .carryingHoleBuildersOnEnteredPlaces)
			var indexByLabel = [String: Int]()
			for (index, dependency) in dependencies.enumerated() where indexByLabel[dependency.property.label] == nil {
				indexByLabel[dependency.property.label] = index
			}
			declaredIndexByLabelOfBody[body] = indexByLabel
			return indexByLabel
		}
		for body in 0..<Int32(world.variantCount) {
			for entry in entries[Int(body)] {
				guard let index = calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
				let callee = cycleVariants[index]
				let declaration = world.declaration(of: callee)
				guard !slots.handsSendablePlaces(to: declaration) else { return nil }
				let bindings = edgeBindings(entry, body)
				GenerationWork.record(bindings.count + 1, by: .carryingHoleBuildersOnEnteredPlaces)
				guard bindings.count <= 1 else { return nil }
				calls.append((caller: body, callee: callee, isBound: !bindings.isEmpty))
				guard let binding = bindings.first else {
					unboundCallsByCaller[body, default: []].append(callee)
					continue
				}
				guard binding.formsRunAfter == nil, !binding.isLetChild, binding.carrierUse == nil, !binding.isCalledInsideFunction else { return nil }
				// A binding whose values read a sibling the caller's type declares after the callee has the body build that sibling
				// first, and a configuration lists its fields in the order its body builds them
				// (`mockConfigurationChildren(of:in:frontier:)`), where 2.4.5 lists them as the type declares them: such a world
				// keeps the line's code.
				let declaredIndexByLabel = declaredIndexByLabel(ofBody: body)
				if let calleeLabel = world.property(of: declaration)?.label, let calleeIndex = declaredIndexByLabel[calleeLabel] {
					GenerationWork.record(binding.fields.count, by: .carryingHoleBuildersOnEnteredPlaces)
					for field in binding.fields where declaredIndexByLabel[field.property.label].map({ $0 > calleeIndex }) ?? false {
						return nil
					}
				}
				let concreteType = MockCarriedPayloads.concreteType(of: declaration, in: world)
				guard typeByConcreteType[concreteType].map({ $0 == binding.boundType }) ?? true else { return nil }
				typeByConcreteType[concreteType] = binding.boundType
				name(binding.bindingName, readBy: callee)
				// The caller reads its own level under the name the binding calls its member on: the mock's builder at the root.
				if body == rootVariant {
					guard case let .nested(_, enumType, _) = binding.type, case let .nested(_, _, generics) = binding.boundType, generics.count == 1, let built = generics.first else { return nil }
					let level = (name: binding.memberCall.parentName, type: ReservedName.levelType(ofEnum: enumType, built: built))
					guard rootLevel.map({ $0.name == level.name && $0.type == level.type }) ?? true else { return nil }
					rootLevel = level
				} else {
					name(binding.memberCall.parentName, readBy: body)
				}
			}
		}
		guard !typeByConcreteType.isEmpty else { return nil }
		// A call whose edge binds nothing hands the member of its callee's case on the caller's level, which 2.4.5 binds on no
		// route through it, as nothing beneath reads it there: each caller whose level is known makes its callees', once.
		var payloads = MockCarriedPayloads(typeByConcreteType: typeByConcreteType, namesByVariant: namesByVariant, rootLevel: rootLevel, rootVariant: rootVariant)
		var variantsByType = [TypeDescription: [VariantID]]()
		for variant in namesByVariant.keys.sorted() where variant != rootVariant {
			variantsByType[MockCarriedPayloads.concreteType(of: world.declaration(of: variant), in: world), default: []].append(variant)
		}
		GenerationWork.record(namesByVariant.count + world.variantCount, by: .carryingHoleBuildersOnEnteredPlaces)
		var known = (0..<Int32(world.variantCount)).filter { payloads.level(of: $0, in: world) != nil }
		var visited = Set(known)
		var typesCarrying = Set<TypeDescription>()
		while let caller = known.popLast() {
			for callee in unboundCallsByCaller[caller] ?? [] {
				GenerationWork.record(1, by: .carryingHoleBuildersOnEnteredPlaces)
				guard let binding = payloads.unboundCarriers(of: callee, from: caller, in: world, seamHoles: seamHoles) else { continue }
				let concreteType = MockCarriedPayloads.concreteType(of: world.declaration(of: callee), in: world)
				guard payloads.typeByConcreteType[concreteType].map({ $0 == binding.boundType }) ?? true else { return nil }
				payloads.typeByConcreteType[concreteType] = binding.boundType
				if payloads.namesByVariant[callee]?.isEmpty ?? true {
					payloads.namesByVariant[callee] = [ReservedName.mockCarriersLocalName]
				}
				if visited.insert(callee).inserted {
					known.append(callee)
				}
				// Every function of the type now reads a level, by the names its own calls read it under: the type's variants
				// are walked once, when it first carries one, however many calls enter it.
				guard typesCarrying.insert(concreteType).inserted else { continue }
				for variant in variantsByType[concreteType] ?? [] where visited.insert(variant).inserted {
					GenerationWork.record(1, by: .carryingHoleBuildersOnEnteredPlaces)
					known.append(variant)
				}
			}
		}
		// Every call of a type that carries a level hands one, and every call of a type that carries none hands none.
		GenerationWork.record(3 * calls.count, by: .carryingHoleBuildersOnEnteredPlaces)
		for call in calls where payloads.carriersType(of: world.declaration(of: call.callee), in: world) != nil {
			guard call.isBound || payloads.unboundCarriers(of: call.callee, from: call.caller, in: world, seamHoles: seamHoles)?.boundType == payloads.carriersType(of: world.declaration(of: call.callee), in: world) else { return nil }
		}
		for call in calls where call.isBound && payloads.carriersType(of: world.declaration(of: call.callee), in: world) == nil {
			return nil
		}
		// A function of a type that carries no level is laid out once, where its type is first built, so the level its call
		// reads is that place's, whichever place calls it: only the mock's own body may hand a cycle's function its level.
		for call in calls where call.isBound && call.caller != rootVariant && payloads.carriersType(of: world.declaration(of: call.caller), in: world) == nil {
			return nil
		}
		return payloads
	}
}
