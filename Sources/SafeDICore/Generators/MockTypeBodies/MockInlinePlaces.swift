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
/// So does a mock build the places beneath a builder that it hands a public mock it calls, where the two are in a loop. The
/// called mock would build the same places of its own with the builder `mock()` takes, if it weren’t handed that one.
///
/// The builder is for no place elsewhere, and for none beneath a public mock whose own module sees what fills it, where the
/// nearest public mock on the way counts. A type that a mock builds both where the builder counts and where it doesn’t has
/// one function, which is told where it is called from (`flags(ofBody:)`).
///
/// Made once per module. A body is visited for each kind of place that it leads to without another public mock built inline
/// between them, at most three times.
struct MockInlinePlaces: Sendable {
	/// - Parameter holeTypes: What the mocks of the module take builders for.
	init(of module: TypeBodies, takingBuildersFor holeTypes: Set<SeamSignature.HoleType>, foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock]) throws {
		guard !holeTypes.isEmpty, !foreignPublicMocks.isEmpty else { return }
		let publicMocks = module.bodies.map { body in
			body.isRoot || body.scope.calledBuilders != nil ? nil : foreignPublicMocks[body.scope.instantiable.concreteInstantiable]
		}
		var spotsByHoleType = [SeamSignature.HoleType: [(body: Int, spot: Int)]]()
		for (index, body) in module.bodies.enumerated() {
			guard case .type = body.kind else { continue }
			let dependencies = body.scope.instantiable.dependencies
			for (spot, item) in body.items.enumerated() where dependencies.indices.contains(Int(item.dependency)) {
				let dependency = dependencies[Int(item.dependency)]
				guard case .instantiated = dependency.source, dependency.property == item.property else { continue }
				let holeType = SeamSignature.HoleType(instantiatedType: dependency.asInstantiatedType.spelledCanonically, builtType: item.property.typeDescription.builtTypeOfWrapper.spelledCanonically)
				guard holeTypes.contains(holeType) else { continue }
				spotsByHoleType[holeType, default: []].append((body: index, spot: spot))
			}
		}
		var sight = ScopeGenerator.DeclaringModulesSight()
		var visits = module.bodies.reduce(module.bodies.count) { $0 + $1.items.count }
		handedCalls = Self.callsHandedToPublicMocks(in: module)
		let callers = MockTypeHomes.callers(in: module)
		// The kinds that no public mock built inline above a place of the kind sees anything for ask one question of a body,
		// and each other kind one of its own.
		var questions = [Question]()
		var questionOfUnseenKinds = Question()
		for (holeType, spots) in spotsByHoleType.sorted(by: { ($0.key.instantiatedType.asSource, $0.key.builtType.asSource) < ($1.key.instantiatedType.asSource, $1.key.builtType.asSource) }) {
			var question = Question(holeTypes: [holeType])
			// The types beneath another public mock built inline are that mock's, so no way passes one.
			var pending = spots.map(\.body)
			while let index = pending.popLast() {
				guard question.leadsToPlace.insert(index).inserted else { continue }
				visits += 1 + callers[index].count
				if let publicMock = publicMocks[index] {
					if try sight.sees(holeType.instantiatedType, declaredBesides: publicMock) {
						question.publicMocksThatSeeFill.insert(index)
					}
				} else {
					pending += callers[index]
				}
			}
			if question.publicMocksThatSeeFill.isEmpty {
				questionOfUnseenKinds.holeTypes.append(holeType)
				questionOfUnseenKinds.leadsToPlace.formUnion(question.leadsToPlace)
			} else {
				questions.append(question)
			}
		}
		if !questionOfUnseenKinds.holeTypes.isEmpty {
			questions.insert(questionOfUnseenKinds, at: 0)
		}
		defer {
			GenerationWork.record(visits, by: .findingInlinePlacesOfMockTypes)
		}
		for question in questions {
			// Where a mock's own types and its public mocks begin, and from there each call that leads to a place.
			var reachByBody = [Int: Reach]()
			var pending: [(body: Int, reach: Reach)] = question.leadsToPlace.compactMap { index in
				if publicMocks[index] != nil {
					(index, question.publicMocksThatSeeFill.contains(index) ? .elsewhere : .beneath)
				} else if module.bodies[index].isRoot {
					(index, .elsewhere)
				} else {
					nil
				}
			}
			while let (index, reach) = pending.popLast() {
				guard reachByBody[index, default: []].isDisjoint(with: reach) else { continue }
				reachByBody[index, default: []].formUnion(reach)
				visits += 1 + module.bodies[index].calls.count
				for (call, called) in module.bodies[index].calls.enumerated().lazy.map({ ($0.offset, Int($0.element.body)) }) where publicMocks[called] == nil && question.leadsToPlace.contains(called) {
					pending.append((called, handedCalls.contains(TypeCodeCall(caller: index, call: Int32(call))) ? .beneath : reach))
				}
			}
			for holeType in question.holeTypes {
				for place in spotsByHoleType[holeType, default: []] where reachByBody[place.body, default: []].contains(.beneath) {
					placesByBody[place.body, default: [:]][place.spot] = Place(holeType: holeType, question: reachByQuestion.count)
				}
			}
			for (index, reach) in reachByBody where reach == [.beneath, .elsewhere] {
				questionsByBody[index, default: []].append(reachByQuestion.count)
			}
			reachByQuestion.append(reachByBody)
		}
		guard !placesByBody.isEmpty else { return }
		loopWithSendableWay = Self.loopsWithSendableWay(in: module)
		visits += module.bodies.count
	}

	/// Kinds of places that one flag tells of whether the builders of `mock()` count for them.
	private struct Question {
		var holeTypes = [SeamSignature.HoleType]()
		/// The bodies above a place of the kinds with no public mock built inline between them, and such a mock itself.
		var leadsToPlace = Set<Int>()
		/// The public mocks among them whose own module sees what fills the places.
		var publicMocksThatSeeFill = Set<Int>()
	}

	private struct Place {
		let holeType: SeamSignature.HoleType
		/// The question that decides whether the builder counts, by its position in `reachByQuestion`.
		let question: Int
	}

	/// Where the mocks build a type.
	private struct Reach: OptionSet {
		let rawValue: UInt8

		/// Where the builders of `mock()` count: beneath a public mock of another module that the mocks build inline and
		/// whose module sees no fill, or beneath what a public mock they call is handed.
		static let beneath = Reach(rawValue: 1 << 0)
		/// Where they don't.
		static let elsewhere = Reach(rawValue: 1 << 1)
	}

	/// The calls that make what the mocks hand public mocks of other modules that they call, in a loop with the call.
	private static func callsHandedToPublicMocks(in module: TypeBodies) -> Set<TypeCodeCall> {
		var handedCalls = Set<TypeCodeCall>()
		for (index, body) in module.bodies.enumerated() {
			for call in body.calls where module.bodies[Int(call.body)].scope.publicMockCall != nil && body.items[Int(call.spot)].loop >= 0 {
				for answer in call.answers {
					switch answer {
					case let .item(item), let .made(item):
						guard case let .built(_, handed, _) = body.items[Int(item)].kind, body.items[Int(item)].loop == body.items[Int(call.spot)].loop else { continue }
						handedCalls.insert(TypeCodeCall(caller: index, call: handed))
					case .forwarded, .field, .row, .handed, .level, .nothing, .notBoundYet:
						continue
					}
				}
			}
		}
		return handedCalls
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

	private var handedCalls = Set<TypeCodeCall>()
	/// By body: each item that is such a place, by the item's index.
	private var placesByBody = [Int: [Int: Place]]()
	/// By question, and by body that leads to a place of its kinds.
	private var reachByQuestion = [[Int: Reach]]()
	/// By body: the questions that differ from call to call of its function.
	private var questionsByBody = [Int: [Int]]()

	/// The bodies that build such a place.
	var bodies: [Int] {
		placesByBody.keys.sorted()
	}

	/// The names of all flags.
	var flagNames: [String] {
		reachByQuestion.indices.map(Self.flagName(ofQuestion:))
	}

	/// The flags that the function of the body takes.
	func flags(ofBody index: Int) -> [String] {
		questionsByBody[index, default: []].map(Self.flagName(ofQuestion:))
	}

	/// What `call` tells the function it calls of where it is called from.
	func flags(at call: TypeCodeCall, in module: TypeBodies) -> [(name: String, value: String)] {
		questionsByBody[Int(module.bodies[call.caller].calls[Int(call.call)].body), default: []].map { question in
			let name = Self.flagName(ofQuestion: question)
			let reach = handedCalls.contains(call) ? .beneath : reachByQuestion[question][call.caller, default: .elsewhere]
			return (name, reach == .beneath ? "true" : reach == .elsewhere ? "false" : name)
		}
	}

	/// What the place that the item builds is a place for, and the flag that says whether a builder counts there, where the
	/// calls of the body's function differ; `nil` where the item is no such place.
	func place(ofItem spot: Int, ofBody body: Int) -> (holeType: SeamSignature.HoleType, flag: String?)? {
		placesByBody[body]?[spot].map { place in
			(place.holeType, reachByQuestion[place.question][body] == .beneath ? nil : Self.flagName(ofQuestion: place.question))
		}
	}

	private static func flagName(ofQuestion question: Int) -> String {
		question == 0 ? ReservedName.mockIsBeneathPublicMockParameterName : "\(ReservedName.mockIsBeneathPublicMockParameterName)_\(question + 1)"
	}
}

extension MockTypeCodeForm {
	/// A place of a public mock built inline is built by the builder `mock()` takes for it, unless an override of its own is
	/// set, which comes first.
	func built(_ value: String, atPlace spot: Int, ofBody index: Int) -> String? {
		let body = bodies[index]
		let item = body.items[spot]
		guard let place = types.inlinePlaces.place(ofItem: spot, ofBody: index) else { return nil }
		let isInLoopWithSendableWay: Bool
		let isNotOverridden: String?
		switch item.kind {
		case let .built(_, call, _):
			isInLoopWithSendableWay = types.inlinePlaces.isLoopWithSendableWay(around: index, and: Int(body.calls[Int(call)].body))
			isNotOverridden = hasNoOverride(at: TypeCodeCall(caller: index, call: call))
		case .alias, .evaluated, .unavailable, .place:
			// Outside a call's fills, `mock()` takes a value of its own for a property that nothing builds.
			guard body.isBuiltInFill else { return nil }
			isInLoopWithSendableWay = false
			isNotOverridden = nil
		}
		guard let builder = builders[MockFilledCallBuilder.Family(holeType: place.holeType, isSendable: body.isSendable || item.property.propertyType.isSendable || isInLoopWithSendableWay)] else { return nil }
		let call = "\(builder.name)(\(builder.takesForwardedValue ? "()" : ""))"
		let wrapper = item.property.typeDescription.unwrapped.spelledForConstruction
		let built = if item.property.propertyType.isConstant {
			call
		} else if builder.takesForwardedValue {
			"\(wrapper)(\(builder.name))"
		} else {
			"\(wrapper) { \(call) }"
		}
		let conditions = [place.flag, builder.isOptional ? "let \(builder.name)" : nil, isNotOverridden].compactMap(\.self)
		return conditions.isEmpty ? built : "if \(conditions.joined(separator: ", ")) { \(built) } else { \(value) }"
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
