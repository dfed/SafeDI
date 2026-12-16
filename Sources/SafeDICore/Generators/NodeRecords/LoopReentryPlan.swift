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

/// The re-entries of a public mock's loops whose members are built two ways, in one mock root's world.
///
/// A function of such a loop is handed one builder value, but which value is right depends on which functions are open
/// around the call. So each function binds a wrapper that enters it again, its re-entry, and hands it down: a call tries
/// the re-entry it is handed before it enters the function afresh with a value of its own, as 2.4.6's nested functions
/// closed on the function around them. A function whose value the re-entries held leave unread gets a second function that
/// takes no value.
///
/// What each function takes and holds is the answer for the loop it is in (`LoopReentryAnswer`), which the module's roots
/// share; this reads the world's loops as the answers' keys (`LoopReentryShape`) and the answers back as its variants and
/// kinds.
///
/// A seam's own root over such a loop has none yet and makes its values by closures (`SeamPayloadMaker`), a known gap.
struct LoopReentryPlan {
	/// What a re-entry is of: the label and type of the property a function builds, a constant's or a wrapper's, as 2.4.6
	/// told its functions apart.
	struct Kind: Hashable {
		let label: String
		let type: TypeDescription

		init(_ property: Property) {
			label = property.label
			type = property.typeDescription
		}
	}

	/// A call in a variant's body of a variant on a cycle.
	struct Call {
		let callee: VariantID
		/// The property the call builds, which another declaration of the callee's identity may build.
		let property: Property
		/// Whether the call binds a builder value for the callee.
		let bindsValue: Bool
	}

	/// What a variant's body builds, as the plan reads it.
	struct Body {
		var calls = [Call]()
		/// The places of variants on no cycle.
		var places = [VariantID]()
	}

	/// Reads the loops of `world` from `bodies`, its variants' bodies.
	init(bodies: [Body], in world: some NodeRecordWholeWorld) {
		self.bodies = bodies
		GenerationWork.record(bodies.reduce(0) { $0 + $1.calls.count + $1.places.count }, by: .readingLoopReentries)
		isOnCycle = (0..<Int32(world.variantCount)).map { world.isOnCycle(world.declaration(of: $0)) }
		properties = (0..<Int32(world.variantCount)).map { world.property(of: world.declaration(of: $0)) }
		functionNames = Set(properties.compactMap(\.self).map { ScopeGenerator.functionName(toBuildPropertyNamed: $0.label) })
		kindByVariant = [Int?](repeating: nil, count: world.variantCount)
		readKinds(in: world)
		readLoops(in: world)
	}

	/// The bodies of `world` before its records walk it, from its calls: a call that closes a cycle on another declaration
	/// of its callee's identity is read here as a call of its callee.
	static func bodies(ofCallsOf world: some NodeRecordWholeWorld, seamHoles: SeamHoles) -> [Body] {
		(0..<Int32(world.variantCount)).map { variant in
			var body = Body()
			let declaration = world.declaration(of: variant)
			for (child, callee) in zip(world.edges(from: declaration), world.calls(of: variant)) {
				guard world.isOnCycle(world.declaration(of: callee)) else {
					body.places.append(callee)
					continue
				}
				guard let property = world.property(of: child) else { continue }
				body.calls.append(Call(callee: callee, property: property, bindsValue: !seamHoles.valuesBindings(onEdgeFrom: world.property(of: declaration), to: property).isEmpty))
			}
			return body
		}
	}

	/// The kinds, in the order of the variants that bind their re-entries.
	private(set) var kinds = [Kind]()
	/// The wrapper each kind's re-entry is of: the kind's type, or an `ErasedInstantiator` of a constant's, which need not be
	/// `Instantiable` as what an `Instantiator` builds must be.
	private(set) var wrapperTypes = [TypeDescription]()
	/// What each kind's re-entry is bound and taken as.
	private(set) var names = [String]()
	/// The kind whose re-entry each variant's function binds.
	private(set) var kindByVariant: [Int?]
	/// The keys of the world's loops.
	private(set) var shapes = [LoopReentryShape]()

	private let bodies: [Body]
	private let isOnCycle: [Bool]
	private let properties: [Property?]
	/// The names of the functions that build the world's variants, after the label of each.
	private let functionNames: Set<String>
	/// Where each variant on a cycle is in `shapes`.
	private var places = [Place?]()
	/// The kinds of each loop, by their numbers in its shape, and each kind's number there.
	private var kindsByLoop = [[Int]]()
	private var numberByKind = [Int]()
	private var answers = [LoopReentryAnswer]()

	private struct Place {
		let loop: Int
		let function: Int
	}

	// MARK: Kinds

	/// The kind `property`'s function would bind a re-entry of, or `nil` where none is made: a lazy wrapper's, or an
	/// optional constant's, which no wrapper builds.
	private static func kind(of property: Property, isErased: Bool) -> (kind: Kind, wrapper: TypeDescription)? {
		switch property.propertyType {
		case .lazilyInstantiated, .sendableLazilyInstantiated:
			nil
		case .constant:
			isErased || property.typeDescription.isOptional ? nil : (Kind(property), .simple(name: Dependency.erasedInstantiatorType, generics: [.void(.tuple), property.typeDescription]))
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			(Kind(property), property.typeDescription)
		}
	}

	private mutating func readKinds(in world: some NodeRecordWholeWorld) {
		// A variant entered by calls of more than one kind holds none of its own: which it is depends on the call.
		var enteredAs = [Kind?](repeating: nil, count: bodies.count)
		var isEnteredAsTwoKinds = [Bool](repeating: false, count: bodies.count)
		for call in bodies.lazy.flatMap(\.calls) {
			let callee = Int(call.callee)
			let kind = Kind(call.property)
			isEnteredAsTwoKinds[callee] = isEnteredAsTwoKinds[callee] || enteredAs[callee].map { $0 != kind } ?? false
			enteredAs[callee] = kind
		}
		var numberByKind = [Kind: Int]()
		for variant in bodies.indices where isOnCycle[variant] && !isEnteredAsTwoKinds[variant] {
			let declaration = world.declaration(of: Int32(variant))
			// A function that takes a forwarded property is handed it by each call, which a re-entry could not take.
			guard let property = properties[variant],
			      !world.scope(of: declaration).instantiable.dependencies.contains(where: { $0.source == .forwarded }),
			      let (kind, wrapper) = Self.kind(of: property, isErased: world.isErased(declaration))
			else { continue }
			if let number = numberByKind[kind] {
				kindByVariant[variant] = number
			} else {
				numberByKind[kind] = kinds.count
				kindByVariant[variant] = kinds.count
				kinds.append(kind)
				wrapperTypes.append(wrapper)
			}
		}
	}

	/// The kind a call that builds `property` tries before it enters `callee` afresh.
	private func kind(triedByCallBuilding property: Property, into callee: VariantID) -> Int? {
		kindByVariant[Int(callee)].flatMap { kinds[$0] == Kind(property) ? $0 : nil }
	}

	// MARK: Loops

	/// Reads the loops: the parts of the calls in which every function reaches every other, where the functions of one kind
	/// count as one, since a call of the kind may enter any of them.
	private mutating func readLoops(in world: some NodeRecordWholeWorld) {
		let kindCount = kinds.count
		func vertex(_ variant: Int) -> Int {
			kindByVariant[variant].map { bodies.count + $0 } ?? variant
		}
		var calleesByVertex = [[Int]](repeating: [], count: bodies.count + kindCount)
		for variant in bodies.indices where isOnCycle[variant] {
			calleesByVertex[vertex(variant)] += bodies[variant].calls.map { vertex(Int($0.callee)) }
		}
		let graph = OrderedGraph(roots: bodies.indices.filter { isOnCycle[$0] }.map(vertex)) { calleesByVertex[$0] }
		var loopByVertex = [Int?](repeating: nil, count: calleesByVertex.count)
		for (node, vertex) in graph.nodes.enumerated() {
			loopByVertex[vertex] = graph.component(of: node)
		}
		let loopByVariant = bodies.indices.map { isOnCycle[$0] ? loopByVertex[vertex($0)] : nil }
		let readsValueItself = variantsReadingValueThemselves(in: world)
		let leadsToRead = variantsLeadingToRead(among: readsValueItself)
		var takesValue = [Bool](repeating: false, count: bodies.count)
		var isEntered = takesValue
		for (caller, body) in bodies.enumerated() {
			for call in body.calls {
				takesValue[Int(call.callee)] = takesValue[Int(call.callee)] || call.bindsValue
				isEntered[Int(call.callee)] = isEntered[Int(call.callee)] || loopByVariant[caller] != loopByVariant[Int(call.callee)]
			}
		}
		var variantsByLoop = [[Int]](repeating: [], count: graph.componentCount)
		for variant in bodies.indices {
			if let loop = loopByVariant[variant] {
				variantsByLoop[loop].append(variant)
			}
		}
		places = [Place?](repeating: nil, count: bodies.count)
		numberByKind = [Int](repeating: 0, count: kindCount)
		for variants in variantsByLoop {
			readLoop(of: variants, loopByVariant: loopByVariant, isEntered: isEntered, takesValue: takesValue, readsValueItself: readsValueItself, leadsToRead: leadsToRead)
		}
	}

	private mutating func readLoop(of variants: [Int], loopByVariant: [Int?], isEntered: [Bool], takesValue: [Bool], readsValueItself: [Bool], leadsToRead: [Bool]) {
		let loop = shapes.count
		// Numbered by a walk from the functions entered, in the order of what they build, so that roots that enter the loop
		// alike number it alike.
		var walked = variants.filter { isEntered[$0] }.map { (variant: $0, text: properties[$0]?.asSource ?? "") }.sorted { ($0.text, $0.variant) < ($1.text, $1.variant) }.map(\.variant)
		for (function, variant) in walked.enumerated() {
			places[variant] = Place(loop: loop, function: function)
		}
		var next = 0
		while next < walked.count {
			for call in bodies[walked[next]].calls where loopByVariant[Int(call.callee)] == loopByVariant[walked[next]] && places[Int(call.callee)] == nil {
				places[Int(call.callee)] = Place(loop: loop, function: walked.count)
				walked.append(Int(call.callee))
			}
			next += 1
		}
		// A function only a re-entry enters, since another of its kind is the one entered.
		for variant in variants where places[variant] == nil {
			places[variant] = Place(loop: loop, function: walked.count)
			walked.append(variant)
		}
		var loopKinds = [Int]()
		var isNumbered = Set<Int>()
		for kind in walked.compactMap({ kindByVariant[$0] }) where isNumbered.insert(kind).inserted {
			numberByKind[kind] = loopKinds.count
			loopKinds.append(kind)
		}
		kindsByLoop.append(loopKinds)
		// A `@Sendable` function closes on no function outside it that is not, as 2.4.6 began a `@Sendable` function's closing
		// afresh.
		let kindsNotSendable = loopKinds.filter { !kinds[$0].type.propertyType.isSendable }
		shapes.append(LoopReentryShape(
			functions: walked.map { variant in
				LoopReentryShape.Function(
					ownKind: kindByVariant[variant].map { numberByKind[$0] },
					calls: bodies[variant].calls.filter { loopByVariant[Int($0.callee)] == loopByVariant[variant] }.map { call in
						LoopReentryShape.Call(callee: places[Int(call.callee)]?.function ?? 0, kind: kind(triedByCallBuilding: call.property, into: call.callee).map { numberByKind[$0] })
					},
					readsItsValue: readsValueItself[variant] || bodies[variant].calls.contains { call in
						loopByVariant[Int(call.callee)] != loopByVariant[variant] && leadsToRead[Int(call.callee)]
					},
					takesValue: takesValue[variant],
					isEntered: isEntered[variant],
					kindsNeverHeld: properties[variant]?.propertyType.isSendable ?? false ? kindsNotSendable.filter { $0 != kindByVariant[variant] }.map { numberByKind[$0] }.sorted() : [],
				)
			},
			kindCount: loopKinds.count,
		))
	}

	/// The variants whose bodies, with the places of variants on no cycle beneath them, hold a hole, or a call on a cycle
	/// that a place beneath them binds a value for.
	private func variantsReadingValueThemselves(in world: some NodeRecordWholeWorld) -> [Bool] {
		var isHeldBy = [[Int]](repeating: [], count: bodies.count)
		var readsValue = [Bool](repeating: false, count: bodies.count)
		for (variant, body) in bodies.enumerated() {
			for place in body.places {
				isHeldBy[Int(place)].append(variant)
			}
			readsValue[variant] = world.kind(of: world.declaration(of: Int32(variant))) == .hole || !isOnCycle[variant] && body.calls.contains(where: \.bindsValue)
		}
		return Self.spreading(readsValue, along: isHeldBy)
	}

	/// The variants that read a value or call one that may.
	private func variantsLeadingToRead(among readsValue: [Bool]) -> [Bool] {
		var callers = [[Int]](repeating: [], count: bodies.count)
		for (variant, body) in bodies.enumerated() {
			for call in body.calls {
				callers[Int(call.callee)].append(variant)
			}
		}
		return Self.spreading(readsValue, along: callers)
	}

	private static func spreading(_ marks: [Bool], along edges: [[Int]]) -> [Bool] {
		var marks = marks
		var open = marks.indices.filter { marks[$0] }
		while let node = open.popLast() {
			GenerationWork.record(edges[node].count, by: .readingLoopReentries)
			for target in edges[node] where !marks[target] {
				marks[target] = true
				open.append(target)
			}
		}
		return marks
	}

	// MARK: Answers

	/// Takes each loop's answer from `answers`, the module's, and the labels each re-entry is handed. Returns whether the
	/// loops can be written with re-entries.
	mutating func take(_ moduleAnswers: LoopReentryAnswers, in world: some NodeRecordWholeWorld) -> Bool {
		answers = shapes.map { moduleAnswers.answer(for: $0) ?? LoopReentryFold.answer(for: $0) }
		guard !answers.contains(where: \.leavesTwoWaysToNeedNoValue), let labels = labelsHandedByKind(in: world) else { return false }
		labelsHanded = labels
		nameKinds()
		for variant in bodies.indices where isReached(Int32(variant), takingNoValue: true) {
			positionOfSecondFunction[Int32(variant)] = secondFunctions.count
			secondFunctions.append(Int32(variant))
		}
		return true
	}

	/// The variants with a second function, which takes no value, in order.
	private(set) var secondFunctions = [VariantID]()
	private var positionOfSecondFunction = [VariantID: Int]()
	/// By kind, the labels its function reads from above that another function of its loop declares: its re-entry is handed
	/// them where it is used, as 2.4.6's nested functions took them.
	private(set) var labelsHanded = [[Property]]()

	/// A re-entry is named after its kind's label, and where another kind of its loop shares the label, after its type too,
	/// never by the order the kinds are met in.
	private mutating func nameKinds() {
		names = [String](repeating: "", count: kinds.count)
		for loopKinds in kindsByLoop {
			let kindsByLabel = Dictionary(grouping: loopKinds) { kinds[$0].label }
			for kind in loopKinds {
				names[kind] = nameApartFromFunctions(builtAs: kinds[kind].type, sharesLabel: kindsByLabel[kinds[kind].label, default: []].count > 1) { ReservedName.reentryName(ofLabel: kinds[kind].label, typeIdentifier: $0) }
			}
		}
	}

	/// `name` without a type, or with that of what is built, where another kind shares the label or a label of the world is
	/// spelled so that the function that builds it has the name already: a local of that name would hide the function.
	private func nameApartFromFunctions(builtAs type: TypeDescription, sharesLabel: Bool = false, _ name: (_ typeIdentifier: String?) -> String) -> String {
		let nameWithoutType = name(nil)
		return sharesLabel || functionNames.contains(nameWithoutType) ? name(type.asIdentifier) : nameWithoutType
	}

	private func labelsHandedByKind(in world: some NodeRecordWholeWorld) -> [[Property]]? {
		var readLabels = [Set<String>](repeating: [], count: kinds.count)
		var requiredLabels = readLabels
		// The labels the kind's own wrappers are built under, each of which its re-entry is.
		var ownLabels = kinds.map { Set([$0.label]) }
		for body in bodies {
			for call in body.calls {
				if let kind = kindByVariant[Int(call.callee)] {
					ownLabels[kind].insert(call.property.label)
				}
			}
		}
		for variant in bodies.indices {
			guard let kind = kindByVariant[variant] else { continue }
			let declaration = world.declaration(of: Int32(variant))
			let declared = Set(NodeRecords.labelsDeclared(by: declaration, in: world))
			for position in world.reads(of: declaration) {
				let read = world.read(position)
				let label = world.text(ofLabel: read.label)
				guard read.channel.readsValueOfLabel, !declared.contains(label) else { continue }
				readLabels[kind].insert(label)
				if case .value = read.channel {
					requiredLabels[kind].insert(label)
				}
			}
		}
		// By label, the kinds whose functions read it, so that each declaration of it is looked at for those alone.
		var kindsReading = [String: [Int]]()
		for kind in kinds.indices {
			for label in readLabels[kind] where !ownLabels[kind].contains(label) {
				kindsReading[label, default: []].append(kind)
			}
		}
		var handed = [[String: TypeDescription]](repeating: [:], count: kinds.count)
		for variant in bodies.indices where isOnCycle[variant] {
			for dependency in world.scope(of: world.declaration(of: Int32(variant))).instantiable.dependencies {
				if case .received = dependency.source {
					continue
				}
				for kind in kindsReading[dependency.property.label, default: []] where kind != kindByVariant[variant] {
					let type = dependency.property.typeDescription.unwrapped
					// A wrapper whose instance is made where it is read can't be handed as the value, nor one label as two types.
					guard dependency.property.propertyType != .lazilyInstantiated, dependency.property.propertyType != .sendableLazilyInstantiated, handed[kind][dependency.property.label].map({ $0 == type }) ?? true else { return nil }
					handed[kind][dependency.property.label] = type
				}
			}
		}
		return kinds.indices.map { kind in
			handed[kind].sorted { $0.key < $1.key }.map { label, type in
				Property(label: label, typeDescription: requiredLabels[kind].contains(label) ? type : .optional(type))
			}
		}
	}

	// MARK: Reading the answers

	/// What a call in a variant's body is, with kinds as the plan numbers them.
	typealias Target = LoopReentryAnswer.Target

	/// Whether any call reaches the function of `variant` that takes its value, or the second, which takes none.
	func isReached(_ variant: VariantID, takingNoValue: Bool) -> Bool {
		answer(of: variant, takingNoValue: takingNoValue)?.isReached ?? false
	}

	/// Whether `variant`'s function, or its second, is written: the second, and the function of a variant on a cycle, only
	/// where a call reaches it.
	func isWritten(_ variant: VariantID, takingNoValue: Bool) -> Bool {
		places[Int(variant)] == nil ? !takingNoValue : isReached(variant, takingNoValue: takingNoValue)
	}

	/// The index of `variant`'s second function among the functions the layout is handed, which follow the `count` first
	/// functions, or `nil` for a first function, whose index is its variant's.
	func index(ofFunctionOf variant: VariantID, takingNoValue: Bool, after count: Int) -> Int? {
		takingNoValue ? positionOfSecondFunction[variant].map { count + $0 } : nil
	}

	/// What the call that builds `property` in `caller`'s body, or its second function's, is.
	func target(ofCallBuilding property: Property, into callee: VariantID, inBodyOf caller: VariantID, takingNoValue: Bool) -> Target {
		guard let place = places[Int(callee)] else { return .withValue }
		let answer = answers[place.loop]
		guard let callerPlace = places[Int(caller)], callerPlace.loop == place.loop else {
			return answer.witnesses[place.function]?.isEmpty ?? false ? .withoutValue : .withValue
		}
		let call = LoopReentryShape.Call(callee: place.function, kind: kind(triedByCallBuilding: property, into: callee).map { numberByKind[$0] })
		let target = answer.target(of: call, in: LoopReentryAnswer.Form(function: callerPlace.function, takesNoValue: takingNoValue))
		return if case let .withoutValueWhereHeld(needed) = target {
			.withoutValueWhereHeld(needed.map { kindsByLoop[place.loop][$0] }.sorted())
		} else {
			target
		}
	}

	/// The kind whose re-entry the call that builds `property` in `caller`'s body tries first: one the body binds or takes.
	func kindTried(byCallBuilding property: Property, into callee: VariantID, inBodyOf caller: VariantID, takingNoValue: Bool) -> Int? {
		kind(triedByCallBuilding: property, into: callee).flatMap { has($0, inBodyOf: caller, takingNoValue: takingNoValue) ? $0 : nil }
	}

	/// Whether `variant`'s function binds `kind`'s re-entry or takes it.
	func has(_ kind: Int, inBodyOf variant: VariantID, takingNoValue: Bool) -> Bool {
		kindByVariant[Int(variant)] == kind || kindsTaken(by: variant, takingNoValue: takingNoValue).contains(kind)
	}

	/// The kinds whose re-entries `variant`'s function takes, in order.
	func kindsTaken(by variant: VariantID, takingNoValue: Bool) -> [Int] {
		guard let place = places[Int(variant)], let answer = answer(of: variant, takingNoValue: takingNoValue) else { return [] }
		return answer.taken.elements.map { kindsByLoop[place.loop][$0] }.sorted()
	}

	/// Whether every route into `variant`'s function holds `kind`'s re-entry, which it then takes as a value that is there.
	func alwaysHolds(_ kind: Int, inBodyOf variant: VariantID, takingNoValue: Bool) -> Bool {
		guard let place = places[Int(variant)], kindsByLoop[place.loop].indices.contains(numberByKind[kind]), kindsByLoop[place.loop][numberByKind[kind]] == kind else { return false }
		return answer(of: variant, takingNoValue: takingNoValue)?.held.contains(numberByKind[kind]) ?? false
	}

	/// The re-entry of `kind` as `variant`'s function takes it.
	func parameter(of kind: Int, inBodyOf variant: VariantID, takingNoValue: Bool) -> Property {
		let type = reentryType(of: kind)
		return Property(label: names[kind], typeDescription: alwaysHolds(kind, inBodyOf: variant, takingNoValue: takingNoValue) ? type : .optional(type))
	}

	/// The re-entries `variant`'s function takes, as its parameters.
	func parameters(of variant: VariantID, takingNoValue: Bool) -> [TypeFactsParameter] {
		kindsTaken(by: variant, takingNoValue: takingNoValue).map { TypeFactsParameter(property: parameter(of: $0, inBodyOf: variant, takingNoValue: takingNoValue), readsInstanceOfWrapper: false) }
	}

	/// A wrapper, or where the re-entry is handed labels, a closure of them that makes it.
	func reentryType(of kind: Int) -> TypeDescription {
		labelsHanded[kind].isEmpty ? wrapperTypes[kind] : .closure(arguments: labelsHanded[kind].map(\.typeDescription), isAsync: false, doesThrow: false, returnType: wrapperTypes[kind])
	}

	/// What a call of `callee`'s function from `caller`'s passes a re-entry it takes.
	enum Argument {
		/// The re-entry, if the body has it.
		case reentry
		/// `nil`: the caller always holds a re-entry beside which it is unneeded.
		case unneeded
		/// The re-entry where none of these kinds, each of which the caller may hold, is held. `extending` is the kind whose own
		/// condition, for the same call, is all of these but that kind.
		case unneededBeside([Int], extending: Int?)
	}

	func argument(for kind: Int, ofCallOf callee: VariantID, takingNoValue: Bool, inBodyOf caller: VariantID, callerTakingNoValue: Bool) -> Argument {
		guard let place = places[Int(callee)], places[Int(caller)]?.loop == place.loop,
		      let answer = answer(of: callee, takingNoValue: takingNoValue),
		      let unneeded = answer.unneeded[numberByKind[kind]], !unneeded.beside.isEmpty,
		      !(takingNoValue && answers[place.loop].witnesses[place.function]?.contains(numberByKind[kind]) ?? false)
		else { return .reentry }
		guard unneeded.beside.isDisjoint(with: self.answer(of: caller, takingNoValue: callerTakingNoValue)?.held ?? LoopReentryKinds()) else { return .unneeded }
		func kindsTakenByCaller(of beside: LoopReentryKinds) -> [Int] {
			beside.elements.map { kindsByLoop[place.loop][$0] }.filter { has($0, inBodyOf: caller, takingNoValue: callerTakingNoValue) }.sorted()
		}
		let beside = kindsTakenByCaller(of: unneeded.beside)
		guard !beside.isEmpty else { return .reentry }
		let extended = unneeded.last.flatMap { last in
			answer.unneeded[last].map { kindsTakenByCaller(of: $0.beside) }.flatMap { $0 == beside.filter { $0 != kindsByLoop[place.loop][last] } && !$0.isEmpty ? kindsByLoop[place.loop][last] : nil }
		}
		return .unneededBeside(beside, extending: extended)
	}

	private func answer(of variant: VariantID, takingNoValue: Bool) -> LoopReentryAnswer.FormAnswer? {
		places[Int(variant)].map { answers[$0.loop][LoopReentryAnswer.Form(function: $0.function, takesNoValue: takingNoValue)] }
	}

	// MARK: Handing re-entries on

	/// Has `call`, a call of `callee`'s function in `caller`'s body, hand each re-entry the function takes: `nil` for one the
	/// body lacks or that is unneeded beside one it always holds, and one unneeded beside others the body may hold only where
	/// it lacks those. Returns the places the call reads its conditions from, which stand before it.
	func hand(to call: inout ClosingPlaceRecord, of callee: VariantID, takingNoValue: Bool, inBodyOf caller: VariantID, callerTakingNoValue: Bool) -> [GeneratedCode] {
		var arguments = call.cycleArguments
		var positionByLabel = [String: Int]()
		for (position, argument) in arguments.enumerated() {
			positionByLabel[argument.argumentLabel] = position
		}
		func passNil(_ label: String) {
			guard let position = positionByLabel[label] else { return }
			arguments[position] = PlaceRead(argumentLabel: label, label: arguments[position].label, property: arguments[position].property, source: .nil)
		}
		var use = call.reentryUse ?? ReentryUse()
		var neededBeside = [(kind: Int, beside: [Int], extending: Int?)]()
		for kind in kindsTaken(by: callee, takingNoValue: takingNoValue) {
			let isHeld = has(kind, inBodyOf: caller, takingNoValue: callerTakingNoValue)
			switch argument(for: kind, ofCallOf: callee, takingNoValue: takingNoValue, inBodyOf: caller, callerTakingNoValue: callerTakingNoValue) {
			case .unneeded:
				passNil(names[kind])
				use.labelsUnneeded.insert(names[kind])
			case .reentry where !isHeld, .unneededBeside where !isHeld:
				passNil(names[kind])
			case .reentry:
				break
			case let .unneededBeside(beside, extending):
				neededBeside.append((kind, beside, extending))
			}
		}
		call.cycleArguments = arguments
		// Each condition made of another's follows it, so that a chain of them is as long as its kinds.
		var places = [GeneratedCode]()
		var nameByKind = [Int: String]()
		for (kind, beside, extending) in neededBeside.sorted(by: { ($0.beside.count, $0.kind) < ($1.beside.count, $1.kind) }) {
			guard beside.count > 1 else {
				use.conditions[names[kind]] = beside.first.map { .missing(names[$0]) }
				continue
			}
			let name = nameApartFromFunctions(builtAs: call.property.typeDescription) { ReservedName.reentryNeedName(of: names[kind], byCallBuilding: call.property.label, typeIdentifier: $0, takingNoValue: takingNoValue) }
			let (conditions, reads): ([String], [String]) = if let extending, let extended = nameByKind[extending] {
				([extended, "\(names[extending]) == nil"], [extended, names[extending]])
			} else {
				(beside.map { "\(names[$0]) == nil" }, beside.map { names[$0] })
			}
			GenerationWork.record(reads.count, by: .readingLoopReentries)
			nameByKind[kind] = name
			use.conditions[names[kind]] = .holds(name)
			places.append(.place(PlacePlan(code: .empty, record: .alias(AliasPlaceRecord(
				property: Property(label: name, typeDescription: .simple(name: "Bool")),
				fulfillingProperty: nil,
				text: "let \(name) = \(conditions.joined(separator: " && "))",
				reads: reads.map(PlaceRead.init(reentryValueNamed:)),
			)))))
		}
		if !use.conditions.isEmpty || !use.labelsUnneeded.isEmpty {
			call.reentryUse = use
		}
		return places
	}

	/// Has `call`, of `callee`'s second function in `caller`'s body, bind what the function builds under a name of its own,
	/// which it returns, where the body has the re-entries of `kinds`, which the function takes as values that are there, and
	/// `nil` elsewhere. A constant is built as it is bound, so one a re-entry the body may hold builds is bound to `nil` where
	/// the body has that re-entry.
	func bindWhereHeld(_ kinds: [Int], _ call: inout ClosingPlaceRecord, into callee: VariantID, inBodyOf caller: VariantID, callerTakingNoValue: Bool) -> String {
		let name = nameApartFromFunctions(builtAs: call.property.typeDescription) { ReservedName.valueOfSecondFunctionName(ofLabel: call.property.label, typeIdentifier: $0) }
		call.rebindsRenameAs = Property(label: name, typeDescription: .optional(call.property.typeDescription.unwrapped))
		var use = call.reentryUse ?? ReentryUse()
		use.bindsWhereHeld = kinds.map { names[$0] }
		if call.property.propertyType.isConstant {
			use.bindsWhereMissing = kindTried(byCallBuilding: call.property, into: callee, inBodyOf: caller, takingNoValue: callerTakingNoValue).map { names[$0] }
		}
		call.reentryUse = use
		return name
	}
}
