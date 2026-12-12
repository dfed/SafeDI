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

/// The structs of holes' routes a member of a public mock's cycle built two ways is handed (`NodeRecords.isBuiltTwoWays`):
/// the mock calls one function per member, which 2.4.5 builds as a place on one path and closes on a place above on
/// another. A call that closes on a place above reads the structs that place was entered with, and after it the places
/// above that place alone, as 2.4.5's call of the enclosing function does; a call that builds a new place makes the
/// structs of the caller's that its edge binds (`SeamHoles.valuesBindings(onEdgeFrom:to:)`), or, along an edge 2.4.5 binds
/// nothing on, the structs 2.4.5 would bind were a place beneath to read one, which no place beneath does
/// (`SeamHoles.valuesBinding(callingMemberOf:on:)`). Only the mock, as it runs, knows which, so each such function takes
/// the places entered above it, each holding its member's structs (`MockEnteredPlacesDeclaration`'s `entering`, the
/// configurations' own lookup, which makes what a new place holds only when that place is entered), and binds its structs
/// of the place it returned to or entered. A difference a parameter can carry is never a variant.
struct MockRouteChain: Sendable {
	/// The slot the member's places are entered under: its cycle identity's (`MockEnteredSlots.slotIndexByDeclaration`).
	let slot: Int
	/// The member calls each call that enters a new place makes on its edge, one per struct type in the order of the
	/// types' spelling, which the function binds of the place it is handed under the names its own body reads them by;
	/// empty for a member that reads no struct and only hands the places on to one that does.
	let bindings: [SeamHoles.ValuesBinding]

	/// The type of what each place of the member holds: its one struct, a tuple of them, or nothing.
	var heldType: TypeDescription {
		if bindings.isEmpty {
			.simple(name: "Void")
		} else if bindings.count == 1 {
			bindings[0].boundType
		} else {
			.tuple(bindings.map { TypeDescription.TupleElement(label: nil, $0.boundType) })
		}
	}

	/// The type of the parameter the member's function takes the places in.
	var parameterType: TypeDescription {
		.simple(name: ReservedName.mockEnteredTypeName, generics: [heldType])
	}

	/// The places that bind each struct of the member of the places its function is handed, first in its body: each read
	/// of the place's configuration, which the place makes the first time it is read, so that a place 2.4.5 binds no struct
	/// at, which no place beneath reads, makes none, and calls no member of the builder a mock is handed.
	func structBindings() -> [GeneratedCode] {
		let held = "\(ReservedName.mockRoutesParameterName).\(ReservedName.mockEnteredConfigurationMemberName)"
		return bindings.enumerated().map { position, binding in
			let text = "var \(binding.bindingName): \(binding.boundType.asSource) { \(bindings.count == 1 ? held : "\(held).\(position)") }"
			return .place(PlacePlan(code: .text("\(text)\n"), record: .alias(AliasPlaceRecord(property: Property(label: binding.bindingName, typeDescription: binding.boundType), fulfillingProperty: nil, text: text, reads: []))))
		}
	}

	/// The argument the member's own function takes.
	var parameter: PassedArgument {
		PassedArgument(parameterName: ReservedName.mockRoutesParameterName, type: parameterType, value: .passedArgument(ReservedName.mockRoutesParameterName), staysOutsideSendableFunctions: true)
	}

	/// The argument a call of the member hands its function from a body that holds the places `callerHoldsPlaces` says, its
	/// function's own, or else none entered: those places, where `handing` is `nil`, a call the member makes of itself along
	/// an edge that binds nothing, which returns to its own place; else those places with the member's slot entered,
	/// holding the structs `handing` makes of the caller's, one of each type the member's places hold, `readingInstancesOf`
	/// the instances the caller's body reads.
	func argument(callerHoldsPlaces: Bool, handing: [SeamHoles.ValuesBinding]?, readingInstancesOf lazilyInstantiatedInstanceProperties: Set<Property>) -> PassedArgument {
		let value: ValuePath
		if let handing {
			let held: ValuePath = callerHoldsPlaces
				? .passedArgument(ReservedName.mockRoutesParameterName)
				: .spliced([.text("\(ReservedName.mockEnteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): ())")])
			let types = Set(bindings.map(\.boundType.asSource))
			let expressions = handing
				.filter { types.contains($0.boundType.asSource) }
				.sorted { $0.boundType.asSource < $1.boundType.asSource }
				.map { $0.expression(readingInstancesOf: lazilyInstantiatedInstanceProperties) }
			let handed = expressions.count == 1 ? expressions[0] : "(\(expressions.joined(separator: ", ")))"
			value = .callHanding(ReservedName.mockEnteringFunctionName, of: held, slot: slot, value: .spliced([.text(handed)]), flags: [])
		} else {
			value = .passedArgument(ReservedName.mockRoutesParameterName)
		}
		return PassedArgument(parameterName: ReservedName.mockRoutesParameterName, type: parameterType, value: value, staysOutsideSendableFunctions: true)
	}
}

extension NodeRecords {
	/// A call of a member of a public mock's cycle, from any body: its caller, the bindings its edge makes
	/// (`SeamHoles.valuesBindings(onEdgeFrom:to:)`), and the property it builds.
	struct MemberCall {
		let caller: VariantID
		let bindings: [SeamHoles.ValuesBinding]
		let property: Property
	}

	/// The route chain of each member of `cycleVariants` that reads a struct of a hole's route, or calls a member that
	/// takes one (`MockRouteChain`): a function takes the places only where it, or a function it calls, reads a struct of
	/// them. `callsByCallee` holds each call of each member; `namesRead` the names of structs each member's body reads;
	/// `memberBinding` the struct a member of a struct the caller holds returns for a property
	/// (`SeamHoles.valuesBinding(callingMemberOf:on:)`).
	/// Empty, so that every call keeps handing the structs its edges bind, where a member's calls bind structs of other
	/// types, or a binding is no member call a place can hold, or a member that takes the places has no slot, or shares
	/// one with a member whose places hold another type, or a call along an edge that binds nothing, of a member that reads
	/// a struct, is made from a body that holds no struct that member's places hold a struct made of.
	static func mockRouteChains(
		of cycleVariants: [VariantID],
		callsByCallee: [VariantID: [MemberCall]],
		namesRead: (VariantID) -> Set<String>,
		slot: (VariantID) -> Int?,
		memberBinding: (Property, SeamHoles.ValuesBinding) -> SeamHoles.ValuesBinding?,
	) -> [VariantID: MockRouteChain] {
		var bindingsByVariant = [VariantID: [SeamHoles.ValuesBinding]]()
		for variant in cycleVariants {
			let calls = callsByCallee[variant] ?? []
			GenerationWork.record(calls.count + calls.reduce(0) { $0 + $1.bindings.count }, by: .routingHoleStructsThroughEnteredPlaces)
			// Each struct type the member's calls bind, under the name its own body reads it by where it reads it.
			var byType = [String: SeamHoles.ValuesBinding]()
			let read = namesRead(variant)
			for call in calls {
				for binding in call.bindings {
					guard binding.formsRunAfter == nil, !binding.isLetChild, binding.carrierUse == nil else { return [:] }
					let type = binding.boundType.asSource
					if byType[type] == nil || read.contains(binding.bindingName) && byType[type]?.bindingName != binding.bindingName && !read.contains(byType[type]?.bindingName ?? "") {
						byType[type] = binding
					}
				}
			}
			for call in calls where !call.bindings.isEmpty {
				guard Set(call.bindings.map(\.boundType.asSource)) == Set(byType.keys), call.bindings.count == byType.count else { return [:] }
			}
			if !byType.isEmpty {
				bindingsByVariant[variant] = byType.sorted { $0.key < $1.key }.map(\.value)
			}
		}
		guard !bindingsByVariant.isEmpty else { return [:] }
		let isMember = Set(cycleVariants)
		// The members that take the places: those that read a struct, and each caller of one that takes them, which hands
		// on the places entered above it, so that a call beneath returns to the place 2.4.5 closes on.
		var takesPlaces = Set(bindingsByVariant.keys)
		var pending = bindingsByVariant.keys.sorted()
		while let callee = pending.popLast() {
			let calls = callsByCallee[callee] ?? []
			GenerationWork.record(calls.count, by: .routingHoleStructsThroughEnteredPlaces)
			for call in calls where isMember.contains(call.caller) && takesPlaces.insert(call.caller).inserted {
				pending.append(call.caller)
			}
		}
		var chains = [VariantID: MockRouteChain]()
		var typeBySlot = [Int: TypeDescription]()
		for variant in takesPlaces.sorted() {
			guard let slot = slot(variant) else { return [:] }
			let chain = MockRouteChain(slot: slot, bindings: bindingsByVariant[variant] ?? [])
			guard typeBySlot[slot].map({ $0 == chain.heldType }) ?? true else { return [:] }
			typeBySlot[slot] = chain.heldType
			chains[variant] = chain
		}
		// A call of a member that reads structs, along an edge that binds none, from another member's body makes each struct
		// of the caller's.
		for variant in bindingsByVariant.keys.sorted() {
			let bindings = bindingsByVariant[variant] ?? []
			for call in callsByCallee[variant] ?? [] where call.bindings.isEmpty && call.caller != variant {
				let callerBindings = chains[call.caller]?.bindings ?? []
				GenerationWork.record(callerBindings.count, by: .routingHoleStructsThroughEnteredPlaces)
				let made = Set(callerBindings.compactMap { memberBinding(call.property, $0)?.boundType.asSource })
				guard Set(bindings.map(\.boundType.asSource)).isSubset(of: made) else { return [:] }
			}
		}
		return chains
	}
}
