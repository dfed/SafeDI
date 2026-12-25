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

/// The places of other modules' public mocks that the module's mocks build inline, not by a call: a type beneath such a
/// mock instantiates there what the module that declares the mock sees nothing for. A mock that takes a builder for those
/// places, since a call of a public mock has places of their kind too, builds them with it, as a call hands it on.
///
/// A type that a mock builds beneath such a public mock and elsewhere too has one function, which is told where it is
/// called from (`Reach.both`).
///
/// So does a mock build the places beneath a builder that it hands a public mock it calls, where the two are in a loop. The
/// called mock would build the same places of its own with the builder `mock()` takes, if it weren’t handed that one.
///
/// Made once per module. A body is visited for each kind of place that it leads to without another public mock built inline
/// between them, at most twice, since each module that declares a public mock sees types of its own, and three times more.
struct MockInlinePlaces: Sendable {
	/// - Parameter holeTypes: What the mocks of the module take builders for.
	init(of module: TypeBodies, takingBuildersFor holeTypes: Set<SeamSignature.HoleType>, foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock]) throws {
		guard !holeTypes.isEmpty, !foreignPublicMocks.isEmpty else { return }
		let publicMocks = module.bodies.map { body in
			body.isRoot || body.scope.calledBuilders != nil ? nil : foreignPublicMocks[body.scope.instantiable.concreteInstantiable]
		}
		var spotsByHoleType = [SeamSignature.HoleType: [(body: Int, spot: Int, type: TypeDescription)]]()
		for (index, body) in module.bodies.enumerated() {
			guard case .type = body.kind else { continue }
			let dependencies = body.scope.instantiable.dependencies
			for (spot, item) in body.items.enumerated() where dependencies.indices.contains(Int(item.dependency)) {
				let dependency = dependencies[Int(item.dependency)]
				guard case .instantiated = dependency.source, dependency.property == item.property else { continue }
				let holeType = SeamSignature.HoleType(instantiatedType: dependency.asInstantiatedType.spelledCanonically, builtType: item.property.typeDescription.builtTypeOfWrapper.spelledCanonically)
				guard holeTypes.contains(holeType) else { continue }
				spotsByHoleType[holeType, default: []].append((body: index, spot: spot, type: dependency.asInstantiatedType))
			}
		}
		var sight = ScopeGenerator.DeclaringModulesSight()
		var visits = module.bodies.reduce(module.bodies.count) { $0 + $1.items.count }
		let isBeneathHanded = Self.reached(from: Self.handedToPublicMocks(in: module), in: module, stoppingAt: module.bodies.indices.map { publicMocks[$0] != nil || module.bodies[$0].scope.calledBuilders != nil })
		let callers = MockTypeHomes.callers(in: module)
		for (holeType, spots) in spotsByHoleType {
			// The types beneath another public mock built inline are that mock's, so no way passes one.
			var leadsToPlace = Set<Int>()
			var pending = spots.map(\.body)
			while let index = pending.popLast() {
				guard leadsToPlace.insert(index).inserted else { continue }
				visits += 1 + callers[index].count
				if publicMocks[index] == nil {
					pending += callers[index]
				}
			}
			var isBeneathBlindModule = Set<Int>()
			for index in leadsToPlace {
				guard let publicMock = publicMocks[index], try !spots.allSatisfy({ try sight.sees($0.type, declaredBesides: publicMock) }) else { continue }
				pending.append(index)
			}
			while let index = pending.popLast() {
				guard isBeneathBlindModule.insert(index).inserted else { continue }
				visits += 1 + module.bodies[index].calls.count
				pending += module.bodies[index].calls.lazy.map { Int($0.body) }.filter { publicMocks[$0] == nil && leadsToPlace.contains($0) }
			}
			for place in spots where isBeneathBlindModule.contains(place.body) || isBeneathHanded[place.body] {
				holeTypesByBody[place.body, default: [:]][place.spot] = holeType
			}
		}
		defer {
			GenerationWork.record(visits, by: .findingInlinePlacesOfMockTypes)
		}
		guard !holeTypesByBody.isEmpty else { return }
		self.isBeneathHanded = isBeneathHanded
		isBuiltInline = publicMocks.map { $0 != nil }
		let isBeneath = Self.reached(from: isBuiltInline.indices.filter { isBuiltInline[$0] }, in: module, stoppingAt: isBuiltInline)
		let isElsewhere = Self.reached(from: module.roots, in: module, stoppingAt: isBuiltInline)
		let leadsToPlace = MockTypeHomes.reaching(bodies, callers: callers)
		loopWithSendableWay = Self.loopsWithSendableWay(in: module)
		visits += 7 * module.bodies.count
		reachByBody = module.bodies.indices.map { index in
			if isBuiltInline[index] || isBeneathHanded[index] {
				.beneath
			} else if isBeneath[index] {
				isElsewhere[index] && leadsToPlace[index] ? .both : .beneath
			} else {
				.elsewhere
			}
		}
	}

	/// The bodies of what the mocks hand public mocks of other modules that they call, in a loop with the call.
	private static func handedToPublicMocks(in module: TypeBodies) -> [Int] {
		module.bodies.flatMap { body in
			body.calls.lazy.filter { module.bodies[Int($0.body)].scope.publicMockCall != nil && body.items[Int($0.spot)].loop >= 0 }.flatMap { call in
				call.answers.compactMap { answer in
					switch answer {
					case let .item(item), let .made(item):
						guard case let .built(handed, _, _) = body.items[Int(item)].kind, body.items[Int(item)].loop == body.items[Int(call.spot)].loop else { return nil }
						return Int(handed)
					case .forwarded, .field, .row, .handed, .level, .nothing, .notBoundYet:
						return nil
					}
				}
			}
		}
	}

	/// Where the mocks build a type, seen from the public mocks of other modules that they build inline.
	enum Reach {
		/// Beneath one of them, or as one of them, or beneath what a called one is handed.
		case beneath
		/// Beneath none.
		case elsewhere
		/// Beneath one on one way and beneath none on another, with a place of theirs in the type or beneath it.
		case both
	}

	/// By body: the bodies reached from `starts` without passing one of `stops`, but for the starts.
	private static func reached(from starts: [Int], in module: TypeBodies, stoppingAt stops: [Bool]) -> [Bool] {
		var isReached = [Bool](repeating: false, count: module.bodies.count)
		var pending = starts
		while let index = pending.popLast() {
			guard !isReached[index] else { continue }
			isReached[index] = true
			pending += module.bodies[index].calls.lazy.map { Int($0.body) }.filter { !stops[$0] }
		}
		return isReached
	}

	/// By body: the loop its type is in, by a number that every body of a type of the loop has, where a way around the loop
	/// starts a `@Sendable` function; `nil` elsewhere. A loop that closes only where a caller fills a place is none: the
	/// called mock decides when to run a fill.
	private static func loopsWithSendableWay(in module: TypeBodies) -> [Int?] {
		var typeByScope = [ObjectIdentifier: Int]()
		let types = module.bodies.map { body in
			typeByScope[ObjectIdentifier(body.scope.identity)] ?? {
				typeByScope[ObjectIdentifier(body.scope.identity)] = typeByScope.count
				return typeByScope.count - 1
			}()
		}
		var children = [Set<Int>](repeating: [], count: typeByScope.count)
		var sendableEdges = [(parent: Int, child: Int)]()
		for (index, body) in module.bodies.enumerated() where body.scope.calledBuilders == nil {
			for call in body.calls {
				let child = types[Int(call.body)]
				children[types[index]].insert(child)
				if body.items[Int(call.spot)].property.propertyType.isSendable {
					sendableEdges.append((types[index], child))
				}
			}
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: children)
		let withSendableWay = Set(sendableEdges.lazy.filter { loops[$0.parent] == loops[$0.child] }.map { loops[$0.parent] })
		return types.map { withSendableWay.contains(loops[$0]) ? loops[$0] : nil }
	}

	private var loopWithSendableWay = [Int?]()

	/// Whether a loop with a `Sendable` way around it holds the types of both bodies.
	func isLoopWithSendableWay(around caller: Int, and called: Int) -> Bool {
		loopWithSendableWay[caller] != nil && loopWithSendableWay[caller] == loopWithSendableWay[called]
	}

	/// By body: what each item that is such a place builds, by the item's index.
	private var holeTypesByBody = [Int: [Int: SeamSignature.HoleType]]()
	private var isBuiltInline = [Bool]()
	private var isBeneathHanded = [Bool]()
	/// Empty where the module's mocks build no such place.
	private var reachByBody = [Reach]()

	/// Whether a builder that the mocks hand a public mock they call, in a loop with the call, leads to the body.
	func isBeneathHandedBuilder(body index: Int) -> Bool {
		!isBeneathHanded.isEmpty && isBeneathHanded[index]
	}

	func reach(ofBody index: Int) -> Reach {
		reachByBody.isEmpty ? .elsewhere : reachByBody[index]
	}

	/// What `call` tells the function it calls of where it is called from; `nil` where the function isn't told.
	func isBeneathPublicMock(at call: TypeCodeCall, in module: TypeBodies) -> String? {
		guard reach(ofBody: Int(module.bodies[call.caller].calls[Int(call.call)].body)) == .both else { return nil }
		return switch reach(ofBody: call.caller) {
		case .beneath: "true"
		case .elsewhere: "false"
		case .both: ReservedName.mockIsBeneathPublicMockParameterName
		}
	}

	/// The bodies that build such a place.
	var bodies: [Int] {
		holeTypesByBody.keys.sorted()
	}

	func holeType(ofItem spot: Int, ofBody body: Int) -> SeamSignature.HoleType? {
		holeTypesByBody[body]?[spot]
	}
}

extension MockTypeCodeForm {
	/// A place of a public mock built inline is built by the builder `mock()` takes for it, unless an override of its own is
	/// set, which comes first.
	func built(_ value: String, atPlace spot: Int, ofBody index: Int) -> String? {
		let body = bodies[index]
		let item = body.items[spot]
		let reach = types.inlinePlaces.reach(ofBody: index)
		guard reach != .elsewhere, let holeType = types.inlinePlaces.holeType(ofItem: spot, ofBody: index) else { return nil }
		let isInLoopWithSendableWay: Bool
		let isNotOverridden: String?
		switch item.kind {
		case let .built(_, call, _):
			// Outside a call's fills and beneath no builder that a called mock is handed, a public mock builds a type that has a
			// configuration itself where the place holds the value, and hands its builder only to a wrapper.
			guard publicMock == nil || body.isBuiltInFill || types.inlinePlaces.isBeneathHandedBuilder(body: index) || !item.property.propertyType.isConstant || !isConfigured(at: TypeCodeCall(caller: index, call: call)) else { return nil }
			isInLoopWithSendableWay = types.inlinePlaces.isLoopWithSendableWay(around: index, and: Int(body.calls[Int(call)].body))
			isNotOverridden = hasNoOverride(at: TypeCodeCall(caller: index, call: call))
		case .alias, .evaluated, .unavailable, .place:
			// Outside a call's fills, `mock()` takes a value of its own for a property that nothing builds.
			guard body.isBuiltInFill else { return nil }
			isInLoopWithSendableWay = false
			isNotOverridden = nil
		}
		guard let builder = builders[MockFilledCallBuilder.Family(holeType: holeType, isSendable: body.isSendable || item.property.propertyType.isSendable || isInLoopWithSendableWay)] else { return nil }
		let call = "\(builder.name)(\(builder.takesForwardedValue ? "()" : ""))"
		let wrapper = item.property.typeDescription.unwrapped.spelledForConstruction
		let built = if item.property.propertyType.isConstant {
			call
		} else if builder.takesForwardedValue {
			"\(wrapper)(\(builder.name))"
		} else {
			"\(wrapper) { \(call) }"
		}
		let conditions = [reach == .both ? ReservedName.mockIsBeneathPublicMockParameterName : nil, builder.isOptional ? "let \(builder.name)" : nil, isNotOverridden].compactMap(\.self)
		return conditions.isEmpty ? built : "if \(conditions.joined(separator: ", ")) { \(built) } else { \(value) }"
	}

	/// Whether what `call` builds has a configuration in the caller's overrides, and not a closure alone.
	private func isConfigured(at call: TypeCodeCall) -> Bool {
		switch bodies[Int(bodies[call.caller].calls[Int(call.call)].body)].mockConstruction.override {
		case .configuration:
			true
		case .none, .overridesOfCalledMock, .closure, .closureInPlaceOfCall:
			false
		}
	}

	/// Whether no closure of the caller's overrides replaces what `call` builds; `nil` where none can.
	private func hasNoOverride(at call: TypeCodeCall) -> String? {
		let called = Int(bodies[call.caller].calls[Int(call.call)].body)
		let isCut = types.places.calls[call.caller][Int(call.call)].isCut
		switch bodies[called].mockConstruction.override {
		case .none, .overridesOfCalledMock:
			return nil
		case .closure, .closureInPlaceOfCall:
			return isCut ? nil : "\(overrideOperand(at: call)) == nil"
		case .configuration:
			let builder = ReservedName.configurationBuilderPropertyName
			guard types.places.takesPlaces[called] else {
				return isCut ? nil : "\(overrideOperand(at: call)).\(builder) == nil"
			}
			return overrideArguments(of: call).first.map { "\($0.value).\(ReservedName.mockEnteredConfigurationMemberName).\(builder) == nil" }
		}
	}
}
