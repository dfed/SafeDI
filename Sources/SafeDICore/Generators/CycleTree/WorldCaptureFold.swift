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

/// The `@Sendable` captures of a root's world (`ScopeGenerator.NonSendableWrapperCapture`): each read, inside a
/// `@Sendable` function, of a wrapper that is not `Sendable` declared outside that function, found by one fold over the
/// world's variants and the calls between them, with no walk per path, as `CaptureFold` finds a plan's.
///
/// Each variant is a body one level deep: its type's receives are its reads from above, and each call hands its callee,
/// for each label the callee reads, the declaration the caller binds or what answers the caller itself
/// (`TypeFactsWorld.sources(ofCall:of:)`). The fold walks the states (variant, label, the scope that declares the label,
/// the outermost `@Sendable` function beneath that scope), each once, from the calls that bind a label a wrapper may
/// answer, on through each call that hands the label on. A read of the label in a state with such a function is a
/// capture of the declaration the scope makes that provides the read's form.
///
/// What is reported is one capture per receive, with the shortest chain the fold meets, its remedy naming every declared
/// wrapper the receive's chains capture: the walk is breadth first, each variant's reads before its calls, its calls in
/// the order its type builds them, so the first chain met among the shortest is the one in declaration order.
///
/// Memory: the states visited, and the declarations of each declaring scope looked up, while the fold runs.
enum WorldCaptureFold {
	/// A `@Sendable` function that encloses a read: the property it builds and the type that declares that property, and,
	/// for a seam's `@Sendable` deferred parameter, the seam.
	private struct Builder: Hashable {
		let property: Property
		let declaringType: TypeDescription
		var seamType: TypeDescription?
		var fillSeamType: TypeDescription?
		var fillIsPassedOn = false
	}

	/// A receive, which `captures(in:…)` reports once, whichever wrappers and `@Sendable` functions its chains capture
	/// through: the user fixes each receive, and one report of each lists every receive that fails.
	private struct CaptureReceive: Hashable {
		let receivedProperty: Property
		let declarationLocation: Dependency.DeclarationLocation?

		init(_ capture: ScopeGenerator.NonSendableWrapperCapture) {
			receivedProperty = capture.receivedProperty
			declarationLocation = capture.declarationLocation
		}
	}

	/// What answers a label for a state: the scope that declares it, and the functions around the read that it is outside.
	private struct Context: Hashable {
		let label: String
		/// The declaration whose scope declares the label, or `aboveRoot` where what the root is handed answers it.
		let declaring: DeclarationID
		/// The field a fill binds the label to, which answers it in place of `declaring`'s declarations.
		let field: CaptureFold.Declaration?
		/// The outermost `@Sendable` function beneath the declaring scope and around the state's body.
		let builder: Builder?
		/// The outermost `@Sendable` function around the state's body, which a mock's read of a form no declaration of the
		/// label provides is captured by; `nil` outside a mock world.
		let outermost: Builder?
		/// Whether a receive only if available of the label is passed `nil` here: the declaration is still being built
		/// around the body, or bound after it.
		let isPassedNilOnlyIfAvailable: Bool
		/// Whether the body is inside a fill's function: a fill of a call inside it is declared where the outermost fill is.
		var isInsideFill = false
		/// Inside a fill, `builder` as it was where the outermost fill is declared, which a fill of a call inside it is built in.
		var builderOutsideFills: Builder?
		/// In a mock world, what the required receives of the label read on the path from the root to the body: each pins
		/// the declaration it reads to its form, so that a receive only if available beneath it of a form no one declaration
		/// provides beside that one is passed `nil` (`MockReceivesPassedNil.labelsPinnedFromAbove`).
		var requiredReadsAbove = Set<Property>()
	}

	private enum Item {
		/// `outerFillCaller`: inside a fill, the state whose body calls the outermost fill.
		case state(State, parent: Int?, segment: [TypeDescription], outerFillCaller: Int? = nil)
		case report(ScopeGenerator.NonSendableWrapperCapture, stateIndex: Int)
	}

	/// What a call of `edgeIndex` of `variant` builds inside: where it fills a hole, the hole and whether the fill's own
	/// function is `@Sendable`.
	private struct CallFunctions {
		/// The outermost `@Sendable` function the call opens, if any.
		let outermost: Builder?
		/// The `@Sendable` function inside the fill's own, in which it builds its property, if any.
		let builtInside: Builder?
		let hole: SeamSignature.Hole?
		/// Every place the fill fills, `hole` first: a fill that stands for places whose fields are equal but declared by
		/// other types binds each place's own declarations.
		let holes: [SeamSignature.Hole]
		/// The labels of the fields the fill binds.
		let fieldLabels: Set<String>
	}

	private struct State: Hashable {
		let variant: VariantID
		let context: Context?
		/// In a mock world, the outermost `@Sendable` function around a body walked with no label.
		let outermost: Builder?
		/// Whether a body walked with no label is inside a fill's function.
		var isInsideFill = false
		/// Where the world shares a variant between paths whose cycles close apart
		/// (`TypeFactsWorld.dropsClosingOfVariantMetAgain`), the variants on cycles on the path to the body, root first; empty
		/// in every other world.
		var stack: [VariantID]
		/// In a mock world, for a body walked with no label, what the required receives of each label read on the path from
		/// the root to it (`Context.requiredReadsAbove`).
		var requiredReadsAbove = [String: Set<Property>]()
	}

	/// A parameter of a function a lazy cycle closes on: the property it binds, and the receive of its label its body's walk
	/// meets first, which its error names.
	private struct CycleParameter {
		let property: Property
		let receiver: TypeFactsVariantCycleParameters.Receiver
	}

	/// What the walk for a receiver visits next: a variant's body, or a call that closes a cycle on a function, which receives
	/// what that function's parameter receives.
	private enum ReceiverEntry {
		case body(VariantID)
		case closingCall(on: VariantID)
	}

	/// A label whose receiver beneath a variant's body is looked for
	/// (`receiver(ofLabel:beneath:in:closedOnVariantByCall:functionParameters:found:)`).
	private struct ReceiverKey: Hashable {
		let variant: VariantID
		let label: String
	}

	/// A function a lazy cycle closes on whose parameter's reads a call made: its variant, the label, and the cycle members on
	/// the path to it, empty unless the fold goes path by path.
	private struct ParameterContextKey: Hashable {
		let callee: VariantID
		let label: String
		let stack: [VariantID]
		/// The `@Sendable` function the call captures the argument in, whose body's receives of the parameter read the
		/// captured wrapper too; `nil` where the call captures nothing.
		let capturingBuilder: Builder?
	}

	/// The answer of a read that what the root is handed answers.
	private static let aboveRoot: DeclarationID = -2

	/// - Parameters:
	///   - world: A root's world.
	///   - rootDeclarations: What the root is handed, by label: a seam's own root's parameters, a public mock's wrapper
	///     parameters. Declared outside every function.
	///   - mockBoundProperties: In a mock root's world, what `mock()` binds for the receives nothing in the tree declares,
	///     each in the form it binds; `nil` in every other world. A receive of another form of such a label, which a
	///     required receive pins, is passed `nil`.
	///   - mockReceivesPinned: In a mock root's world, by label and then by the concrete type that declares each, the
	///     receives only if available a required receive pins, which the mock passes `nil` wherever their type is built
	///     (`MockReceivesPassedNil.pinnedWhereverBuilt`).
	///   - functionParameters: Where the root's code is laid out from its node records, the parameters each variant's
	///     function takes (`NodeRecords.functionParametersByVariant`), which a call that closes a cycle passes: each variant
	///     is then one function, whichever path reaches it, so the fold goes path by path nowhere and solves no cycle
	///     function. `nil` for a root that keeps its tree, where the world's cycle fold answers them, and for a mock root,
	///     whose fold takes the facts' parameters of each variant a call closes on instead.
	///   - callPlaces: The fields of the places of the calls the module's worlds hold, which every root's fold shares.
	static func captures(
		in world: some NodeRecordWholeWorld,
		rootDeclarations: [String: [CaptureFold.Declaration]],
		mockBoundProperties: Set<Property>?,
		mockReceivesPinned: [String: [TypeDescription: Set<Property>]] = [:],
		mockPromotedProperties: Set<Property> = [],
		functionParameters: [[Property]]? = nil,
		callPlaces: inout CallPlaces,
	) -> [ScopeGenerator.NonSendableWrapperCapture] {
		let isMockWorld = mockBoundProperties != nil
		let mockBoundLabels = mockBoundProperties.map { Set($0.map(\.label)) }
		let mockBoundForms = Set((mockBoundProperties ?? []).map(\.asUnwrappedProperty))
		// The labels a wrapper that is not `Sendable` can answer: those any scope declares as one, or, in a mock world,
		// any type receives as one, which `mock()` may bind.
		var wrapperLabels = Set(rootDeclarations.filter { $0.value.contains { $0.property.propertyType.isNonSendableWrapper } }.keys)
		for declaration in 0..<Int32(world.declarationCount) {
			let scope = world.scope(of: declaration)
			for dependency in scope.instantiable.dependencies {
				if dependency.property.propertyType.isNonSendableWrapper, !dependency.source.isReceived || isMockWorld {
					wrapperLabels.insert(dependency.property.label)
				}
				// An alias receives its fulfilling property's label, which `mock()` may bind too.
				if isMockWorld, case let .aliased(fulfillingProperty, _, _) = dependency.source, fulfillingProperty.propertyType.isNonSendableWrapper {
					wrapperLabels.insert(fulfillingProperty.label)
				}
			}
			for edge in world.edgeFacts(from: declaration) {
				if let property = world.property(of: edge.child), property.propertyType.isNonSendableWrapper {
					wrapperLabels.insert(property.label)
				}
			}
			for case let .fill(hole, _, _) in scope.holeArguments {
				for field in hole.fields where field.property.propertyType.isNonSendableWrapper {
					wrapperLabels.insert(field.property.label)
				}
			}
		}
		guard !wrapperLabels.isEmpty else { return [] }

		var declarationsByDeclaration = [DeclarationID: [String: [CaptureFold.Declaration]]]()
		func declarations(ofLabel label: String, declaredBy declaration: DeclarationID) -> [CaptureFold.Declaration] {
			guard declaration >= 0 else { return rootDeclarations[label] ?? [] }
			if let declarations = declarationsByDeclaration[declaration] {
				return declarations[label] ?? []
			}
			let declarations = declarationsByLabel(madeBy: declaration, in: world)
			declarationsByDeclaration[declaration] = declarations
			return declarations[label] ?? []
		}

		func type(of declaration: DeclarationID) -> TypeDescription {
			world.scope(of: declaration).instantiable.concreteInstantiable
		}

		// Each fill by the position of its edge among the world's edges.
		var fillByEdge = [Int32: TypeFactsFill]()
		var fillIndexByEdge = [Int32: Int]()
		for index in 0..<world.fillCount {
			let fill = world.fill(index)
			fillByEdge[fill.edge] = fill
			fillIndexByEdge[fill.edge] = index
		}

		// The calls that close a cycle on a body being built above them, in a walk of the variants from the root in the
		// order each body builds its calls: such a call builds nothing, and hands the function only its parameters. By each
		// closing call, the variant whose builder function it calls.
		var closedOnVariantByCall = [Int64: VariantID]()
		func callKey(_ variant: VariantID, _ edgeIndex: Int) -> Int64 {
			Int64(variant) << 32 | Int64(edgeIndex)
		}
		// The calls of a member of a cycle that builds in a `@Sendable` function, by `callKey`, found in the same walk: what a
		// mock's world folds into the value form of a wrapper crossing into such a function, below, without a pass of its own
		// over the world's variants.
		var callsIntoSendableCycleMember = [Int64]()
		// Whether the walk meets a member of a cycle again, from a second path: only then are the world's members built two
		// ways, whose functions alone take a crossing wrapper's value (`NodeRecords`' `worldCrossesIntoSendableFunction`);
		// a world built one way captures the wrapper, and the fold reports that.
		var meetsCycleMemberAgain = false
		if (0..<Int32(world.declarationCount)).contains(where: world.isOnCycle) {
			// The variant on the walk's stack of each cycle identity (the property and the concrete type built): a call of one
			// being built calls its function, as today's tree closes the cycle on that place, whichever variant it reaches.
			var variantOnStack = [CycleID: VariantID]()
			var isVisited = [Bool](repeating: false, count: world.variantCount)
			var walk: [(variant: VariantID, next: Int, order: [Int])] = []
			func enter(_ variant: VariantID) {
				isVisited[Int(variant)] = true
				variantOnStack[world.cycle(of: world.declaration(of: variant))] = variant
				let order = world.edgeFacts(from: world.declaration(of: variant)).enumerated().sorted { $0.element.buildPosition < $1.element.buildPosition }.map(\.offset)
				walk.append((variant, 0, order))
			}
			enter(world.rootVariant)
			while let top = walk.last {
				guard top.next < top.order.count else {
					variantOnStack[world.cycle(of: world.declaration(of: top.variant))] = nil
					walk.removeLast()
					continue
				}
				walk[walk.count - 1].next += 1
				let edgeIndex = top.order[top.next]
				let calls = world.calls(of: top.variant)
				let callee = calls[calls.startIndex + edgeIndex]
				if world.isOnCycle(world.declaration(of: callee)), NodeRecords.buildsInSendableFunction(world.declaration(of: callee), in: world) {
					callsIntoSendableCycleMember.append(callKey(top.variant, edgeIndex))
				}
				if let closedOn = variantOnStack[world.cycle(of: world.declaration(of: callee))] {
					closedOnVariantByCall[callKey(top.variant, edgeIndex)] = closedOn
				} else if !isVisited[Int(callee)] {
					enter(callee)
				} else if world.isOnCycle(world.declaration(of: callee)) {
					meetsCycleMemberAgain = true
				}
			}
		}
		// The parameters each function a cycle closes on takes: the records' where the root's code is laid out from them, and
		// in a mock's world, whose captures are asked before its records are made, the facts' parameters of each variant a
		// call closes on (`TypeFactsWorld.parameters(of:arrivals:in:)`), each found once.
		let functionParameters: [[Property]]? = functionParameters ?? {
			guard isMockWorld, let cycleFacts = world.cycleFacts else { return nil }
			var parameters = [[Property]](repeating: [], count: world.variantCount)
			let closedOnVariants = Set(closedOnVariantByCall.values)
			guard !closedOnVariants.isEmpty else { return parameters }
			let arrivals = TypeFactsReadArrivals(world: world)
			// The declarations of each label on each cycle, which the records read as declared between a function and a call
			// that closes on it (`labelsDeclaredBetween`): the closing call passes its own declaration of such a label, so the
			// function takes it as a parameter, though the call that builds the variant hands it from above, where the facts'
			// outcomes, which join only the calls into the variant, see a capture.
			var declarationsByLabelByComponent = [ComponentID: [String: Set<DeclarationID>]]()
			func declarations(ofLabel label: String, onCycleOf declaration: DeclarationID) -> Set<DeclarationID> {
				let component = world.component(of: declaration)
				if declarationsByLabelByComponent[component] == nil {
					var declarationsByLabel = [String: Set<DeclarationID>]()
					for member in 0..<Int32(world.declarationCount) where world.isOnCycle(member) && world.component(of: member) == component {
						for child in world.edges(from: member) {
							if let childLabel = world.property(of: child)?.label {
								declarationsByLabel[childLabel, default: []].insert(member)
							}
						}
					}
					declarationsByLabelByComponent[component] = declarationsByLabel
				}
				return declarationsByLabelByComponent[component]?[label] ?? []
			}
			for variant in closedOnVariants {
				var variantParameters = world.parameters(of: variant, arrivals: arrivals, in: cycleFacts).map(\.property)
				let declaration = world.declaration(of: variant)
				let reads = world.reads(of: declaration)
				let outcomes = world.outcomes(of: variant)
				for offset in 0..<reads.count {
					let read = reads[reads.startIndex + offset]
					let label = world.text(ofLabel: world.read(read).label)
					switch outcomes[outcomes.startIndex + offset] {
					case .captured, .readBeforeSendableFunction:
						guard world.read(read).channel.readsValueOfLabel,
						      !variantParameters.contains(where: { $0.label == label }),
						      declarations(ofLabel: label, onCycleOf: declaration).contains(where: { $0 != declaration }),
						      let parameter = world.parameterType(of: variant, read, arrivals: arrivals)
						else { continue }
						variantParameters.append(parameter.property)
					case .none, .parameter, .keysVariant:
						continue
					}
				}
				parameters[Int(variant)] = variantParameters
			}
			// A function built inside a `@Sendable` function takes the value of a lazy wrapper that is not `Sendable`, and so does
			// each place whose call of it is made inside such a builder, as the records lay them out
			// (`NodeRecords.crossesIntoSendableFunction(_:)`): each call reads the wrapper's instance, so nothing captures it.
			// Each variant's parameters' positions by label, made once for a variant a value is folded into and kept as
			// parameters are added, so each label is found in one step.
			var indexByLabelByVariant = [VariantID: [String: Int]]()
			func takingValue(_ parameter: TypeFactsParameter, into variant: VariantID) {
				let value = NodeRecords.valueForm(of: parameter).property
				var indexByLabel = indexByLabelByVariant[variant] ?? Dictionary(parameters[Int(variant)].enumerated().map { ($0.element.label, $0.offset) }, uniquingKeysWith: { first, _ in first })
				if let index = indexByLabel[value.label] {
					parameters[Int(variant)][index] = value
				} else {
					indexByLabel[value.label] = parameters[Int(variant)].count
					parameters[Int(variant)].append(value)
				}
				indexByLabelByVariant[variant] = indexByLabel
			}
			// In the order of the variants and of each one's calls, which the parameters' order follows.
			var declaredByVariant = (variant: VariantID(-1), labels: Set<String>())
			for key in meetsCycleMemberAgain ? callsIntoSendableCycleMember.sorted() : [] {
				let variant = VariantID(truncatingIfNeeded: key >> 32)
				if declaredByVariant.variant != variant {
					declaredByVariant = (variant, Set(NodeRecords.labelsDeclared(by: world.declaration(of: variant), in: world)))
				}
				let calls = world.calls(of: variant)
				let callee = calls[calls.startIndex + Int(key & 0xFFFFFFFF)]
				for parameter in world.parameters(of: callee, arrivals: arrivals, in: cycleFacts) where NodeRecords.crossesIntoSendableFunction(parameter) && !declaredByVariant.labels.contains(parameter.property.label) {
					takingValue(parameter, into: callee)
					takingValue(parameter, into: variant)
				}
			}
			return parameters
		}()
		// Where the world shares a variant between paths whose cycles close apart, its marks and the walk above hold for the
		// first path alone, so the fold carries each state's cycle heads and closes cycles on them, as the tree does per path
		// (`PathClosings`).
		var closings = PathClosings(world: world, closedOnVariantByCall: closedOnVariantByCall, foldsPerPath: functionParameters == nil && world.dropsClosingOfVariantMetAgain)
		func functions(ofCall edgeIndex: Int, of variant: VariantID, beneath stack: [VariantID]) -> CallFunctions {
			let declaration = world.declaration(of: variant)
			let edgeFacts = world.edgeFacts(from: declaration)
			let edge = edgeFacts[edgeFacts.startIndex + edgeIndex]
			let calls = world.calls(of: variant)
			// The builder function a lazy cycle closes on is `@Sendable` where a call of it is made in a `@Sendable` function,
			// though no `Sendable` wrapper opens it; any other body built in such a function opens nothing of its own.
			let callee = calls[calls.startIndex + edgeIndex]
			let opens = edge.opens.isSendable || closings.isMadeSendableByClosingCall(callee, beneath: stack)
			guard let property = world.property(of: edge.child) else { return CallFunctions(outermost: nil, builtInside: nil, hole: nil, holes: [], fieldLabels: []) }
			let edges = world.edges(from: declaration)
			if edge.isFill, let fill = fillByEdge[Int32(edges.startIndex + edgeIndex)] {
				// A fill is declared where the seam is called, and builds the hole's property inside its own function.
				let childScope = world.scope(of: edge.child)
				let holes = world.scope(of: declaration).holeArguments.compactMap { argument -> SeamSignature.Hole? in
					guard case let .fill(hole, scope, _) = argument, hole.property == property, scope.identity === childScope.identity else { return nil }
					return hole
				}
				if let hole = holes.first {
					// The edge's function is the fill's own; the property it builds opens one of its own only where it is a
					// `Sendable` wrapper's, or the function a cycle marks `@Sendable` closes on it.
					let builtOpens = property.propertyType.isSendable || closings.isMadeSendableByClosingCall(callee, beneath: stack)
					let builtInside = builtOpens ? Builder(property: property, declaringType: hole.ownerType) : nil
					let fillBuilder = fill.buildsInSendableFunction ? Builder(property: hole.property, declaringType: hole.ownerType, fillSeamType: hole.scopeSeamType, fillIsPassedOn: hole.enumPlace?.isBuiltBySendableBuilder != true) : nil
					let fieldLabels = Set(world.fields(ofFill: Int(fillIndexByEdge[fill.edge] ?? 0)).map { world.text(ofLabel: WorldLabelID($0.label)) })
					return CallFunctions(outermost: fillBuilder ?? builtInside, builtInside: builtInside, hole: hole, holes: holes, fieldLabels: fieldLabels)
				}
			}
			let builder = opens ? Builder(property: property, declaringType: type(of: declaration)) : nil
			return CallFunctions(outermost: builder, builtInside: builder, hole: nil, holes: [], fieldLabels: [])
		}

		/// The receives of `variant`'s type of `label`, each with whether it is only if available and where it is declared.
		func receives(ofLabel label: String, in variant: VariantID) -> [(property: Property, isOnlyIfAvailable: Bool, declarationLocation: Dependency.DeclarationLocation?)] {
			let declaration = world.declaration(of: variant)
			let scope = world.scope(of: declaration)
			switch world.kind(of: declaration) {
			case .alias, .hole:
				// An alias is bound in its parent's body, whose scope it holds, where it reads its fulfilling property. A hole
				// receives nothing: its property is instantiated, never aliased, so it finds no fulfilling property.
				guard let aliasProperty = world.property(of: declaration),
				      let aliasDependency = scope.instantiable.dependencies.first(where: { $0.property == aliasProperty }),
				      case let .aliased(fulfillingProperty, _, onlyIfAvailable) = aliasDependency.source,
				      fulfillingProperty.label == label
				else { return [] }
				return [(fulfillingProperty, onlyIfAvailable, aliasDependency.declarationLocation)]
			case .constant, .instantiator, .erasedInstantiator, .lazy, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
				return scope.instantiable.dependencies.compactMap { dependency in
					guard case let .received(onlyIfAvailable) = dependency.source, dependency.property.label == label else { return nil }
					return (dependency.property, onlyIfAvailable, dependency.declarationLocation)
				}
			}
		}

		/// The function a call of a seam's generated initializer by `variant` takes `label` in, where the seam defers it
		/// `@Sendable`.
		func seamDeferralBuilder(ofLabel label: String, in variant: VariantID) -> Builder? {
			let declaration = world.declaration(of: variant)
			guard let seamCall = world.scope(of: declaration).seamCall,
			      seamCall.parameters.contains(where: { $0.property.label == label && $0.deferral == .deferred(isSendable: true) }),
			      let property = world.property(of: declaration)
			else { return nil }
			return Builder(property: property, declaringType: type(of: declaration), seamType: type(of: declaration))
		}

		// The parameters each function a lazy cycle closes on takes, by label. Where the root's records were made, each
		// variant's function takes what its record declares (`NodeRecords.functionParametersByVariant`), with the receiver
		// `receiver(ofLabel:beneath:in:closedOnVariantByCall:functionParameters:found:)` finds; elsewhere the world's cycle
		// fold, made the first time a call that closes a cycle is handed a value: most worlds' folds never ask, and the
		// cycle fold walks the whole world.
		var placeCycleParameters: TypeFactsVariantCycleParameters?
		var madePlaceCycleParameters = false
		var receiversFound = [ReceiverKey: TypeFactsVariantCycleParameters.Receiver?]()
		func parameter(ofLabel label: String, of variant: VariantID) -> CycleParameter? {
			if let functionParameters {
				guard let property = functionParameters[Int(variant)].first(where: { $0.label == label }),
				      let receiver = Self.receiver(ofLabel: label, beneath: variant, in: world, closedOnVariantByCall: closedOnVariantByCall, functionParameters: functionParameters, found: &receiversFound)
				else { return nil }
				return CycleParameter(property: property, receiver: receiver)
			}
			if !madePlaceCycleParameters {
				placeCycleParameters = world.cycleFacts.map { world.placeCycleParameters(in: $0) }
				madePlaceCycleParameters = true
			}
			return placeCycleParameters?.parameters(of: variant).first { $0.parameter.property.label == label }.map { CycleParameter(property: $0.parameter.property, receiver: $0.receiver) }
		}
		var parameterContextsMade = Set<ParameterContextKey>()

		/// Whether `source` hands the callee what answers the caller: a pass-through, or a member of a loop of builders the
		/// caller rebinds at the top of its builder function, which reads the declaration the caller reads.
		func isHandedOn(_ source: AnswerSource) -> Bool {
			switch source.kind {
			case .passedThrough:
				true
			case .bound:
				world.answer(source.answer).form == .madeAgain
			case .none:
				false
			}
		}

		var visited = Set<State>()
		var outerFillCallerByState = [Int?]()
		var parentByState = [Int?]()
		var segmentByState = [[TypeDescription]]()
		func chain(toState index: Int) -> [TypeDescription] {
			var segments = [[TypeDescription]]()
			var current: Int? = index
			while let state = current {
				segments.append(segmentByState[state])
				current = parentByState[state]
			}
			return segments.reversed().flatMap(\.self)
		}
		var captureByReceive = [CaptureReceive: ScopeGenerator.NonSendableWrapperCapture]()
		var reportedReceives = [CaptureReceive]()
		// Each receive's declared wrappers its chains capture, in the order the fold meets them: its one report's remedy
		// names every one, since the receive fails until each is `Sendable`.
		var wrapperDeclarationsByReceive = [CaptureReceive: [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration]]()

		func segmentOfVariant(_ variant: VariantID) -> [TypeDescription] {
			switch world.kind(of: world.declaration(of: variant)) {
			case .alias, .hole:
				[]
			case .constant, .instantiator, .erasedInstantiator, .lazy, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
				[type(of: world.declaration(of: variant))]
			}
		}

		let rootReads = world.reads(of: world.rootDeclaration)
		var rootItems = [Item]()
		rootItems.append(.state(State(variant: world.rootVariant, context: nil, outermost: nil, stack: closings.pushing(world.rootVariant, onto: [])), parent: nil, segment: segmentOfVariant(world.rootVariant)))
		var rootLabels = Set<String>()
		for readID in rootReads {
			let read = world.read(readID)
			guard read.channel.asksAboutLabel else { continue }
			let label = world.text(ofLabel: read.label)
			guard wrapperLabels.contains(label), rootLabels.insert(label).inserted else { continue }
			let isBound = rootDeclarations[label] != nil || mockBoundLabels?.contains(label) == true
			rootItems.append(.state(State(variant: world.rootVariant, context: Context(label: label, declaring: aboveRoot, field: nil, builder: nil, outermost: nil, isPassedNilOnlyIfAvailable: !isBound), outermost: nil, stack: closings.pushing(world.rootVariant, onto: [])), parent: nil, segment: segmentOfVariant(world.rootVariant)))
		}
		// Breadth first, so a state is first met on its shortest path and the chain a report shows is the shortest one.
		var queue = rootItems
		var itemsTaken = 0
		while itemsTaken < queue.count {
			let item = queue[itemsTaken]
			itemsTaken += 1
			switch item {
			case let .report(capture, stateIndex):
				// Each receive is reported once, with the shortest chain the fold meets, and the first met among the shortest:
				// the fold goes breadth first, in declaration order, so the chain shown follows from the graph.
				let receive = CaptureReceive(capture)
				if let declaringType = capture.wrapperDeclaringType {
					wrapperDeclarationsByReceive[receive, default: []].append(ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(declaringType: declaringType, declarationLocation: capture.wrapperDeclarationLocation))
				}
				let chain = chain(toState: stateIndex) + capture.chain
				if let reported = captureByReceive[receive] {
					guard chain.count < reported.chain.count else { continue }
				} else {
					reportedReceives.append(receive)
				}
				captureByReceive[receive] = capture.withChain(chain)
			case let .state(state, parent, segment, outerFillCaller):
				guard visited.insert(state).inserted else { continue }
				let stateIndex = parentByState.count
				parentByState.append(parent)
				segmentByState.append(segment)
				outerFillCallerByState.append(outerFillCaller)
				let isInsideFill = state.context?.isInsideFill ?? state.isInsideFill
				/// The state a call of `functions` from this body descends from, and the outermost fill's caller beneath it: a
				/// fill of a call inside a fill is declared where the outermost fill is, so its chain goes from there.
				func descent(through functions: CallFunctions) -> (parent: Int?, outerFillCaller: Int?) {
					guard functions.hole != nil else { return (stateIndex, outerFillCaller) }
					return isInsideFill ? (outerFillCaller, outerFillCaller) : (stateIndex, stateIndex)
				}
				/// Where `callee`, called at `edgeIndex`, takes `label` as a parameter of the function a lazy cycle closes on: the
				/// capture the call makes reading it among `declarations`, inside `builder`, and the body's own reads of the
				/// parameter, declared inside the function, which the first call met makes.
				func passParameter(_ cycleParameter: CycleParameter, ofLabel label: String, to callee: VariantID, at edgeIndex: Int, declaredBy declaring: DeclarationID, declarations: [CaptureFold.Declaration], isPassedNil: Bool, builder: Builder?, functions: CallFunctions) {
					let parameterProperty = cycleParameter.property
					let unwrappedParameter = parameterProperty.asUnwrappedProperty
					var capturedDeclaration: CaptureFold.Declaration?
					// A call that passes `nil`, where the label's declaration is still being built around it or is bound after it,
					// captures nothing, as a receive only if available that the call passes `nil` reads nothing. Only the callee's
					// receives only if available of the label are passed `nil` (`ReadChannel.optional`): where its tree also reads the
					// label by a required receive (`ReadChannel.value`), the call is judged as passing the declaration.
					let passesNilToOnlyIfAvailableReads = isPassedNil && world.reads(of: world.declaration(of: callee)).contains { readID in
						let read = world.read(readID)
						return read.channel == .optional && world.text(ofLabel: read.label) == label
					} && !world.reads(of: world.declaration(of: callee)).contains { readID in
						let read = world.read(readID)
						return read.channel == .value && world.text(ofLabel: read.label) == label
					}
					// A call that passes `nil` for a wrapper's value that the function takes where the wrapper would cross into a
					// `@Sendable` function (`NodeRecords.valueForm(of:)`), beneath the wrapper still being built, captures nothing either.
					let passesNilToValueOfWrapper = isPassedNil && parameterProperty.typeDescription.isOptional && !unwrappedParameter.propertyType.isLazilyInstantiated && !world.reads(of: world.declaration(of: callee)).contains { readID in
						let read = world.read(readID)
						return read.channel == .value && world.text(ofLabel: read.label) == label
					}
					if !passesNilToOnlyIfAvailableReads, !passesNilToValueOfWrapper, let builder, let declaration = declarations.first(where: { $0.provides(unwrappedParameter) && !$0.property.propertyType.isNonSendableWrapper }) ?? declarations.first(where: { $0.provides(unwrappedParameter) }), declaration.property.propertyType.isNonSendableWrapper {
						let calleeType = type(of: world.declaration(of: callee))
						items.append(.report(ScopeGenerator.NonSendableWrapperCapture(
							receivedProperty: parameterProperty,
							declarationLocation: cycleParameter.receiver.declarationLocation,
							chain: cycleParameter.receiver.type == calleeType ? [calleeType] : [calleeType, cycleParameter.receiver.type],
							sendableBuilder: builder.property,
							sendableBuilderDeclaringType: builder.declaringType,
							capturingSeamType: builder.seamType,
							capturingFillSeamType: builder.fillSeamType,
							capturingFillIsPassedOn: builder.fillIsPassedOn,
							wrapperProperty: declaration.property,
							wrapperDeclaringType: declaration.declaringType,
							wrapperDeclarationLocation: declaration.declarationLocation,
						), stateIndex: stateIndex))
						capturedDeclaration = declaration
					}
					// A call that closes the cycle only passes the argument: the body is the one the call that enters the function
					// builds, which reads the parameter as that call passes it. Where the world shares the callee between paths,
					// each path's call enters a function of its own.
					let calleeStack = closings.pushing(callee, onto: state.stack)
					// Where the call captures the argument inside a `@Sendable` function, each receive of the parameter in the body
					// reads the captured wrapper, inside that function, as 2.4.5 reported it: the body is walked once more for each
					// such function, never once per path.
					let capturingBuilder = isPassedNil || capturedDeclaration == nil ? nil : builder
					guard closings.closedOn(ofCall: edgeIndex, of: state.variant, beneath: state.stack) == nil, parameterContextsMade.insert(ParameterContextKey(callee: callee, label: label, stack: calleeStack, capturingBuilder: capturingBuilder)).inserted else { return }
					// The body reads the parameter as the first call met passes it: the declaration it passes, or, where it passes
					// `nil`, the function's own parameter, which no scope of the tree declares. A captured argument is the declaration
					// the call captures.
					let passed = isPassedNil ? nil : capturingBuilder != nil ? capturedDeclaration : declarations.first { $0.property.asUnwrappedProperty == unwrappedParameter }
					let field = CaptureFold.Declaration(
						property: passed?.property ?? parameterProperty,
						instanceProperty: parameterProperty.asLazilyInstantiatedInstancePropertyOfDeclaredBinding,
						declaringType: passed?.declaringType,
						declarationLocation: passed?.declarationLocation,
					)
					items.append(.state(State(variant: callee, context: Context(
						label: label,
						declaring: declaring,
						field: field,
						builder: capturingBuilder,
						outermost: nil,
						isPassedNilOnlyIfAvailable: false,
					), outermost: nil, stack: calleeStack), parent: descent(through: functions).parent, segment: segmentOfVariant(callee), outerFillCaller: descent(through: functions).outerFillCaller))
				}
				let variant = state.variant
				let declaration = world.declaration(of: variant)
				var items = [Item]()
				let calls = world.calls(of: variant)
				let edgeOrder = world.edgeFacts(from: declaration).enumerated().sorted { $0.element.buildPosition < $1.element.buildPosition }.map(\.offset)
				if let context = state.context {
					// What the body's own required receives of the label read pins what the receives beneath it read, in a mock,
					// except in the trees of the children the mock root promotes, which production builds above it.
					var requiredReadsAbove = context.requiredReadsAbove
					if isMockWorld {
						for receive in receives(ofLabel: context.label, in: variant) where !receive.isOnlyIfAvailable {
							requiredReadsAbove.insert(receive.property.asUnwrappedProperty)
						}
					}
					// The body's own receives of the label.
					for receive in receives(ofLabel: context.label, in: variant) where mockReceivesPinned[context.label]?[type(of: declaration)]?.contains(receive.property) != true {
						// A context with no builder reads a binding inside the function around it: the instantiator's own rebinding
						// (`calleeRebindsLabel` below), which answers only the forms its property provides.
						let builder = context.builder ?? seamDeferralBuilder(ofLabel: context.label, in: variant)
						let unwrappedReceive = receive.property.asUnwrappedProperty
						let declarations = context.field.map { [$0] } ?? declarations(ofLabel: context.label, declaredBy: context.declaring)
						let wrapper: CaptureFold.Declaration
						let capturingBuilder: Builder
						if let declaration = declarations.first(where: { $0.provides(unwrappedReceive) && !$0.property.propertyType.isNonSendableWrapper }) ?? declarations.first(where: { $0.provides(unwrappedReceive) }) {
							// A receive only if available that the call passes `nil` reads nothing.
							guard let builder, declaration.property.propertyType.isNonSendableWrapper, !receive.isOnlyIfAvailable || !context.isPassedNilOnlyIfAvailable else { continue }
							wrapper = declaration
							capturingBuilder = builder
						} else if mockBoundForms.contains(unwrappedReceive), receive.property.propertyType.isNonSendableWrapper,
						          !receive.isOnlyIfAvailable || !context.requiredReadsAbove.contains(where: { !DependencyTreeGenerator.oneDeclarationFulfills([unwrappedReceive], and: [$0]) }),
						          let outermostBuilder = context.outermost ?? builder
						{
							// No declaration provides the receive's form: `mock()` binds it at the root, also where the declaration of
							// its label above passes `nil` for that form, and an instantiator's rebinding of another form does not
							// answer it either.
							wrapper = CaptureFold.Declaration(property: receive.property, instanceProperty: nil, declaringType: nil, declarationLocation: nil)
							capturingBuilder = outermostBuilder
						} else {
							continue
						}
						let capture = ScopeGenerator.NonSendableWrapperCapture(
							receivedProperty: receive.property,
							declarationLocation: receive.declarationLocation,
							chain: [],
							sendableBuilder: capturingBuilder.property,
							sendableBuilderDeclaringType: capturingBuilder.declaringType,
							capturingSeamType: capturingBuilder.seamType,
							capturingFillSeamType: capturingBuilder.fillSeamType,
							capturingFillIsPassedOn: capturingBuilder.fillIsPassedOn,
							wrapperProperty: wrapper.property,
							wrapperDeclaringType: wrapper.declaringType,
							wrapperDeclarationLocation: wrapper.declarationLocation,
						)
						items.append(.report(capture, stateIndex: stateIndex))
					}
					// Each call that hands the label on.
					for edgeIndex in edgeOrder {
						let callee = calls[calls.startIndex + edgeIndex]
						let calleeReads = world.reads(of: world.declaration(of: callee))
						let handingSources = zip(world.sources(ofCall: edgeIndex, of: variant), calleeReads).filter { source, readID in
							let read = world.read(readID)
							return isHandedOn(source) && read.channel.asksAboutLabel && world.text(ofLabel: read.label) == context.label
						}.map(\.0)
						guard !handingSources.isEmpty else { continue }
						// A member of a loop of builders the caller makes again is given, never still being built.
						let isMadeAgain = handingSources.contains { $0.kind == .bound }
						let functions = functions(ofCall: edgeIndex, of: variant, beneath: state.stack)
						// A fill's field hides the caller's declaration of its label.
						guard !functions.fieldLabels.contains(context.label) else { continue }
						if let cycleParameter = parameter(ofLabel: context.label, of: closings.closedOn(ofCall: edgeIndex, of: variant, beneath: state.stack) ?? callee) {
							// The call evaluates the argument at its place, inside the callee's own `Sendable` wrapper's closure.
							let argumentBuilder = context.builder ?? (world.property(of: world.declaration(of: callee))?.propertyType.isSendable == true ? functions.builtInside : nil)
							passParameter(cycleParameter, ofLabel: context.label, to: callee, at: edgeIndex, declaredBy: context.declaring, declarations: context.field.map { [$0] } ?? declarations(ofLabel: context.label, declaredBy: context.declaring), isPassedNil: context.isPassedNilOnlyIfAvailable, builder: argumentBuilder, functions: functions)
							continue
						}
						// A call that closes a cycle builds nothing: the body is read where its function is declared.
						guard closings.closedOn(ofCall: edgeIndex, of: variant, beneath: state.stack) == nil else { continue }
						let edgeBuilder = functions.outermost
						// A fill of a call inside a fill is declared where the outermost fill is, outside the functions between.
						let isFillCall = functions.hole != nil
						let builderAround = isFillCall && context.isInsideFill ? context.builderOutsideFills : context.builder
						let calleeBuilder = builderAround ?? edgeBuilder
						items.append(.state(State(variant: callee, context: Context(
							label: context.label,
							declaring: context.declaring,
							field: context.field,
							builder: calleeBuilder,
							outermost: isMockWorld ? context.outermost ?? edgeBuilder : nil,
							isPassedNilOnlyIfAvailable: context.isPassedNilOnlyIfAvailable && !isMadeAgain,
							isInsideFill: context.isInsideFill || isFillCall,
							builderOutsideFills: context.isInsideFill ? context.builderOutsideFills : (isFillCall ? context.builder : calleeBuilder),
							requiredReadsAbove: variant == world.rootVariant && world.property(of: world.declaration(of: callee)).map(mockPromotedProperties.contains) == true ? context.requiredReadsAbove : requiredReadsAbove,
						), outermost: nil, stack: closings.pushing(callee, onto: state.stack)), parent: descent(through: functions).parent, segment: segmentOfVariant(callee), outerFillCaller: descent(through: functions).outerFillCaller))
					}
				} else {
					// What the body's own required receives read, beside those above it, for the labels it hands on.
					var requiredReadsAbove = state.requiredReadsAbove
					if isMockWorld, world.kind(of: declaration) != .alias, world.kind(of: declaration) != .hole {
						for dependency in world.scope(of: declaration).instantiable.dependencies {
							switch dependency.source {
							case .received(onlyIfAvailable: false):
								requiredReadsAbove[dependency.property.label, default: []].insert(dependency.property.asUnwrappedProperty)
							case let .aliased(fulfillingProperty, _, onlyIfAvailable: false):
								requiredReadsAbove[fulfillingProperty.label, default: []].insert(fulfillingProperty.asUnwrappedProperty)
							case .instantiated, .forwarded, .received(onlyIfAvailable: true), .aliased(_, _, onlyIfAvailable: true):
								break
							}
						}
					}
					for edgeIndex in edgeOrder {
						let callee = calls[calls.startIndex + edgeIndex]
						let calleeDeclaration = world.declaration(of: callee)
						// The children the mock root promotes are built above the mocked type in production.
						let calleeReadsAbove = variant == world.rootVariant && world.property(of: calleeDeclaration).map(mockPromotedProperties.contains) == true ? state.requiredReadsAbove : requiredReadsAbove
						let functions = functions(ofCall: edgeIndex, of: variant, beneath: state.stack)
						let edgeBuilder = functions.outermost
						let outermost = isMockWorld ? state.outermost ?? edgeBuilder : nil
						let isFillCall = functions.hole != nil
						let calleeIsInsideFill = state.isInsideFill || isFillCall
						let isClosingCall = closings.closedOn(ofCall: edgeIndex, of: variant, beneath: state.stack) != nil
						if !isClosingCall {
							items.append(.state(State(variant: callee, context: nil, outermost: outermost, isInsideFill: calleeIsInsideFill, stack: closings.pushing(callee, onto: state.stack), requiredReadsAbove: calleeReadsAbove), parent: descent(through: functions).parent, segment: segmentOfVariant(callee), outerFillCaller: descent(through: functions).outerFillCaller))
						}
						// Each label the call binds that a wrapper may answer, once.
						var boundLabels = [String: (declaring: DeclarationID, isPassedNilOnlyIfAvailable: Bool)]()
						for (source, readID) in zip(world.sources(ofCall: edgeIndex, of: variant), world.reads(of: calleeDeclaration)) where source.kind == .bound {
							let read = world.read(readID)
							guard read.channel.asksAboutLabel else { continue }
							let label = world.text(ofLabel: read.label)
							guard wrapperLabels.contains(label) else { continue }
							if isHandedOn(source) {
								// A member of a loop of builders the caller declares, which the member's function makes again: given.
								guard !declarations(ofLabel: label, declaredBy: declaration).isEmpty else { continue }
								if boundLabels[label] == nil {
									// The function a lazy cycle closes on takes such a member as a parameter, which the caller, building it
									// after the call, passes `nil`. A place outside the cycle that takes a mate it makes again as a parameter
									// (`NodeRecords`' `makesMatesAgainOutsideTheCycle`) is passed the caller's own, made again first.
									let isPassedNil = (isClosingCall || world.isOnCycle(calleeDeclaration)) && parameter(ofLabel: label, of: closings.closedOn(ofCall: edgeIndex, of: variant, beneath: state.stack) ?? callee) != nil
									boundLabels[label] = (declaration, isPassedNil)
								}
								continue
							}
							let isStillBeingBuilt = world.property(of: calleeDeclaration)?.label == label && source.payload == declaration
							let answerForm = world.answer(source.answer).form
							let isPassedNil = isStillBeingBuilt || answerForm == .none || answerForm == .beingBuilt
							if let bound = boundLabels[label] {
								boundLabels[label] = (bound.declaring, bound.isPassedNilOnlyIfAvailable || (read.channel == .optional && isPassedNil))
							} else {
								boundLabels[label] = (source.payload, isStillBeingBuilt || (read.channel == .optional && isPassedNil))
							}
						}
						for (label, bound) in boundLabels.sorted(by: { $0.key < $1.key }) where !functions.fieldLabels.contains(label) {
							if let cycleParameter = parameter(ofLabel: label, of: closings.closedOn(ofCall: edgeIndex, of: variant, beneath: state.stack) ?? callee) {
								let argumentBuilder = world.property(of: calleeDeclaration)?.propertyType.isSendable == true ? functions.builtInside : nil
								passParameter(cycleParameter, ofLabel: label, to: callee, at: edgeIndex, declaredBy: bound.declaring, declarations: declarations(ofLabel: label, declaredBy: bound.declaring), isPassedNil: bound.isPassedNilOnlyIfAvailable, builder: argumentBuilder, functions: functions)
								continue
							}
							guard !isClosingCall else { continue }
							// In a mock, an instantiator's function rebinds the instantiator at its top, so the callee's tree reads that
							// binding, inside the function, never the caller's declaration across it, as 2.4.6's mocks do. Production
							// reports that receive as a capture of the caller's declaration, as 2.4.5 did
							// (`run_throwsSendableCaptureError_whenTypeReceivingItsOwnBuilderIsBuiltAgainInsideSendableBuilderOfItsTree`).
							let calleeRebindsLabel = isMockWorld && bound.declaring == declaration && world.property(of: calleeDeclaration).map { $0.label == label && $0.propertyType.isAnyInstantiator } == true
							let labelBuilder = calleeRebindsLabel ? nil : edgeBuilder
							items.append(.state(State(variant: callee, context: Context(
								label: label,
								declaring: bound.declaring,
								field: nil,
								builder: labelBuilder,
								outermost: outermost,
								isPassedNilOnlyIfAvailable: bound.isPassedNilOnlyIfAvailable,
								isInsideFill: calleeIsInsideFill,
								builderOutsideFills: calleeIsInsideFill ? nil : labelBuilder,
								requiredReadsAbove: calleeReadsAbove[label] ?? [],
							), outermost: nil, stack: closings.pushing(callee, onto: state.stack)), parent: descent(through: functions).parent, segment: segmentOfVariant(callee), outerFillCaller: descent(through: functions).outerFillCaller))
						}
						// Each label nothing in the tree binds for the call that `mock()` binds at the root, read outside every
						// function between the root and the call: inside the outermost `@Sendable` one around the call.
						if let mockBoundLabels, !isClosingCall {
							var unboundLabels = Set<String>()
							for (source, readID) in zip(world.sources(ofCall: edgeIndex, of: variant), world.reads(of: calleeDeclaration)) where source.kind == .none {
								let read = world.read(readID)
								guard read.channel.asksAboutLabel else { continue }
								let label = world.text(ofLabel: read.label)
								guard mockBoundLabels.contains(label), wrapperLabels.contains(label), boundLabels[label] == nil, !functions.fieldLabels.contains(label) else { continue }
								unboundLabels.insert(label)
							}
							for label in unboundLabels.sorted() {
								items.append(.state(State(variant: callee, context: Context(
									label: label,
									declaring: aboveRoot,
									field: nil,
									builder: outermost,
									outermost: outermost,
									isPassedNilOnlyIfAvailable: false,
									isInsideFill: calleeIsInsideFill,
									builderOutsideFills: calleeIsInsideFill ? nil : outermost,
									requiredReadsAbove: calleeReadsAbove[label] ?? [],
								), outermost: nil, stack: closings.pushing(callee, onto: state.stack)), parent: descent(through: functions).parent, segment: segmentOfVariant(callee), outerFillCaller: descent(through: functions).outerFillCaller))
							}
						}
						// The fields a fill binds, declared inside its own function, outside the one it builds its property in.
						if !functions.holes.isEmpty {
							for field in callPlaces.fillFields(ofHoles: functions.holes, filledBy: world.scope(of: declaration)) where functions.fieldLabels.contains(field.property.label) {
								items.append(.state(State(variant: callee, context: Context(
									label: field.property.label,
									declaring: aboveRoot,
									field: field,
									builder: functions.builtInside,
									outermost: outermost,
									isPassedNilOnlyIfAvailable: false,
									isInsideFill: true,
								), outermost: nil, stack: closings.pushing(callee, onto: state.stack)), parent: descent(through: functions).parent, segment: segmentOfVariant(callee), outerFillCaller: descent(through: functions).outerFillCaller))
							}
						}
					}
				}
				queue.append(contentsOf: items)
			}
		}
		GenerationWork.record(itemsTaken, by: .foldingWorldCaptures)
		let captures = reportedReceives.compactMap { receive in
			captureByReceive[receive].map { capture in
				var capture = capture
				capture.otherWrapperDeclarations = (wrapperDeclarationsByReceive[receive] ?? []).filter { $0.declaringType != capture.wrapperDeclaringType || $0.declarationLocation != capture.wrapperDeclarationLocation }.uniqued()
				return capture
			}
		}
		// Where each variant's function is laid out once for every path, a receive reads, on another path, a declaration no
		// call hands its function. Its type must match the receive's all the same, so the remedy of a capture of a declared
		// wrapper names every declaration of the label a path above the receive meets first. Found only for the errors.
		guard functionParameters != nil, captures.contains(where: { $0.wrapperDeclaringType != nil }) else { return captures }
		var parents = [[VariantID]](repeating: [], count: world.variantCount)
		for parent in 0..<VariantID(world.variantCount) {
			for callee in world.calls(of: parent) {
				parents[Int(callee)].append(parent)
			}
		}
		return captures.map { capture in
			guard let declaringType = capture.wrapperDeclaringType else { return capture }
			let unwrappedReceive = capture.receivedProperty.asUnwrappedProperty
			let label = capture.wrapperProperty.label
			var others = [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration]()
			var visited = Set<VariantID>()
			var pending = (0..<VariantID(world.variantCount)).filter { variant in
				world.scope(of: world.declaration(of: variant)).instantiable.dependencies.contains { $0.property.label == label && $0.declarationLocation == capture.declarationLocation }
			}
			while let variant = pending.popLast() {
				for parent in parents[Int(variant)] where visited.insert(parent).inserted {
					let declared = declarations(ofLabel: label, declaredBy: world.declaration(of: parent)).filter { $0.provides(unwrappedReceive) }
					guard declared.isEmpty else {
						for declaration in declared where declaration.property.propertyType.isNonSendableWrapper {
							guard let type = declaration.declaringType, type != declaringType || declaration.declarationLocation != capture.wrapperDeclarationLocation else { continue }
							others.append(ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(declaringType: type, declarationLocation: declaration.declarationLocation))
						}
						continue
					}
					pending.append(parent)
				}
			}
			var capture = capture
			capture.otherWrapperDeclarations = (capture.otherWrapperDeclarations + others).uniqued()
			return capture
		}
	}

	/// The declarations `declaration` makes for the scopes it builds, by label, each label's in the order the tree looks
	/// a receive up among them: what its type forwards, what a mock root cannot build, its children in the order it
	/// builds them. Each names the type that declares it where
	/// that type's declaration of the property is not a receive.
	private static func declarationsByLabel(madeBy declaration: DeclarationID, in world: some NodeRecordWholeWorld) -> [String: [CaptureFold.Declaration]] {
		let scope = world.scope(of: declaration)
		let declaringType = scope.instantiable.concreteInstantiable
		var declarationLocationByProperty = [Property: Dependency.DeclarationLocation?]()
		for dependency in scope.instantiable.dependencies where !dependency.source.isReceived {
			declarationLocationByProperty[dependency.property] = dependency.declarationLocation
		}
		var declarations = [String: [CaptureFold.Declaration]]()
		func append(_ property: Property, instanceProperty: Property?) {
			let declarationLocation = declarationLocationByProperty[property]
			declarations[property.label, default: []].append(CaptureFold.Declaration(
				property: property,
				instanceProperty: instanceProperty,
				declaringType: declarationLocation == nil ? nil : declaringType,
				declarationLocation: declarationLocation ?? nil,
			))
		}
		for dependency in scope.instantiable.dependencies.filter({ $0.source == .forwarded }) + scope.instantiatedDependenciesNotGenerated {
			append(dependency.property, instanceProperty: dependency.lazilyInstantiatedInstanceProperty)
		}
		for edge in world.edgeFacts(from: declaration).sorted(by: { $0.buildPosition < $1.buildPosition }) {
			guard let property = world.property(of: edge.child) else { continue }
			let instanceProperty = switch world.kind(of: edge.child) {
			case .alias:
				property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			case .constant, .instantiator, .erasedInstantiator, .lazy, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy, .hole:
				property.asLazilyInstantiatedInstanceProperty
			}
			append(property, instanceProperty: instanceProperty)
		}
		return declarations
	}

	/// The receive of `label` that the walk of `variant`'s body meets first, depth first in call order, each variant once:
	/// the type that receives it and where. A call that closes a cycle (`closedOnVariantByCall`) on a function that takes
	/// `label` receives what that function's parameter receives. `nil` where nothing beneath receives the label. Each
	/// variant's answer is found once per root, and a function met again while its own answer is being found answers `nil`
	/// there, so the walks together visit each variant once per label asked.
	private static func receiver(
		ofLabel label: String,
		beneath variant: VariantID,
		in world: some NodeRecordWholeWorld,
		closedOnVariantByCall: [Int64: VariantID],
		functionParameters: [[Property]],
		found: inout [ReceiverKey: TypeFactsVariantCycleParameters.Receiver?],
	) -> TypeFactsVariantCycleParameters.Receiver? {
		let key = ReceiverKey(variant: variant, label: label)
		if let answer = found[key] {
			return answer
		}
		found[key] = .some(nil)
		var answer: TypeFactsVariantCycleParameters.Receiver?
		var visited = Set<VariantID>()
		var entries = [ReceiverEntry.body(variant)]
		while answer == nil, let entry = entries.popLast() {
			switch entry {
			case let .closingCall(closedOn):
				answer = receiver(ofLabel: label, beneath: closedOn, in: world, closedOnVariantByCall: closedOnVariantByCall, functionParameters: functionParameters, found: &found)
			case let .body(body):
				guard visited.insert(body).inserted else { continue }
				let instantiable = world.scope(of: world.declaration(of: body)).instantiable
				answer = ScopeGenerator.receivesFromAbove(ofOwnDependencies: instantiable.dependencies).first { $0.property.label == label }.map {
					TypeFactsVariantCycleParameters.Receiver(type: instantiable.concreteInstantiable, declarationLocation: $0.dependency.declarationLocation)
				}
				var children = [ReceiverEntry]()
				for (edgeIndex, callee) in world.calls(of: body).enumerated() {
					if let closedOn = closedOnVariantByCall[Int64(body) << 32 | Int64(edgeIndex)] {
						if functionParameters[Int(closedOn)].contains(where: { $0.label == label }) {
							children.append(.closingCall(on: closedOn))
						}
					} else {
						children.append(.body(callee))
					}
				}
				// The entry visited next is the last one, so the first call goes last.
				entries.append(contentsOf: children.reversed())
			}
		}
		found[key] = .some(answer)
		return answer
	}
}

/// How the capture fold closes cycles (`WorldCaptureFold`): from the walk's first path in a world that closes each
/// variant's cycles one way, and per path, by the variant of each cycle head on it, in a world that shares a variant
/// between paths whose cycles close apart (`TypeFactsWorld.dropsClosingOfVariantMetAgain`). Holds the world itself, so
/// the fold's own functions capture none of this.
///
/// Workaround: Swift 6.4.2's optimizer crashed a release build ("Found over consume?!" in CopyPropagation) on
/// `WorldCaptureFold.captures(in:rootDeclarations:mockBoundProperties:mockReceivesPinned:functionParameters:callPlaces:)` while these functions were
/// nested in it, capturing its world argument; held in this struct, nothing nested captures them.
private struct PathClosings<World: NodeRecordWholeWorld> {
	init(world: World, closedOnVariantByCall: [Int64: VariantID], foldsPerPath: Bool) {
		self.world = world
		self.closedOnVariantByCall = closedOnVariantByCall
		self.foldsPerPath = foldsPerPath
		// Only a cycle's head, where a path enters it, is ever closed on, so a state carries the variant of each head on its
		// path, in the heads' order, and no other member: paths that differ only in the members between heads meet again.
		headOrder = foldsPerPath ? CycleHeads.order(in: world) : [:]
	}

	/// The variant a call of `edgeIndex` of `variant`, beneath `stack`, closes a cycle on, or `nil` where it builds its
	/// callee.
	func closedOn(ofCall edgeIndex: Int, of variant: VariantID, beneath stack: [VariantID]) -> VariantID? {
		guard foldsPerPath else { return closedOnVariantByCall[Int64(variant) << 32 | Int64(edgeIndex)] }
		let calls = world.calls(of: variant)
		let identity = world.cycle(of: world.declaration(of: calls[calls.startIndex + edgeIndex]))
		return stack.first { world.cycle(of: world.declaration(of: $0)) == identity }
	}

	/// `stack` with `callee` in place of the variant of its cycle identity, where the fold is per path and `callee` is a
	/// cycle's head.
	func pushing(_ callee: VariantID, onto stack: [VariantID]) -> [VariantID] {
		guard let order = headOrder[world.cycle(of: world.declaration(of: callee))] else { return stack }
		var pushed = stack.filter { headOrder[world.cycle(of: world.declaration(of: $0))] != order }
		let position = pushed.firstIndex { headOrder[world.cycle(of: world.declaration(of: $0))] ?? 0 > order } ?? pushed.endIndex
		pushed.insert(callee, at: position)
		return pushed
	}

	/// Whether a call beneath `callee`'s own body, built beneath `stack`, closes a cycle on it inside a `@Sendable`
	/// function, which makes its function `@Sendable` too.
	mutating func isMadeSendableByClosingCall(_ callee: VariantID, beneath stack: [VariantID]) -> Bool {
		guard foldsPerPath else { return world.isMadeSendableByClosingCall(callee) }
		guard world.isOnCycle(world.declaration(of: callee)) else { return false }
		let calleeStack = pushing(callee, onto: stack)
		if let isMadeSendable = isMadeSendableByStack[calleeStack] {
			return isMadeSendable
		}
		var isMadeSendable = false
		var bodies: [(variant: VariantID, stack: [VariantID], isInsideSendableFunction: Bool)] = [(callee, calleeStack, false)]
		while !isMadeSendable, let body = bodies.popLast() {
			let calls = world.calls(of: body.variant)
			let edgeFacts = world.edgeFacts(from: world.declaration(of: body.variant))
			for edgeIndex in 0..<calls.count {
				let child = calls[calls.startIndex + edgeIndex]
				let opensSendableFunction = body.isInsideSendableFunction || edgeFacts[edgeFacts.startIndex + edgeIndex].opens.isSendable
				if let closed = closedOn(ofCall: edgeIndex, of: body.variant, beneath: body.stack) {
					isMadeSendable = isMadeSendable || (closed == callee && opensSendableFunction)
				} else {
					bodies.append((child, pushing(child, onto: body.stack), opensSendableFunction || isMadeSendableByClosingCall(child, beneath: body.stack)))
				}
			}
		}
		isMadeSendableByStack[calleeStack] = isMadeSendable
		return isMadeSendable
	}

	private let world: World
	private let closedOnVariantByCall: [Int64: VariantID]
	private let foldsPerPath: Bool
	private let headOrder: [CycleID: Int]
	/// Per stack of cycle heads, beneath which a callee's own body is built: whether a closing call makes its function
	/// `@Sendable`.
	private var isMadeSendableByStack = [[VariantID]: Bool]()
}

extension ScopeGenerator.NonSendableWrapperCapture {
	/// This capture, with `chain` as its chain.
	fileprivate func withChain(_ chain: [TypeDescription]) -> ScopeGenerator.NonSendableWrapperCapture {
		ScopeGenerator.NonSendableWrapperCapture(
			receivedProperty: receivedProperty,
			declarationLocation: declarationLocation,
			chain: chain,
			sendableBuilder: sendableBuilder,
			sendableBuilderDeclaringType: sendableBuilderDeclaringType,
			capturingSeamType: capturingSeamType,
			capturingFillSeamType: capturingFillSeamType,
			capturingFillIsPassedOn: capturingFillIsPassedOn,
			wrapperProperty: wrapperProperty,
			wrapperDeclaringType: wrapperDeclaringType,
			wrapperDeclarationLocation: wrapperDeclarationLocation,
		)
	}
}

extension ScopeGenerator.SeamRoot {
	/// What a seam's own root is handed, by label: each parameter, outside every function, a deferred one as the
	/// `LazilyInstantiated` its body holds it in.
	func captureDeclarations(of seam: Instantiable) -> [String: [CaptureFold.Declaration]] {
		let autoclosureCallByLabel = autoclosureCallByLabel(of: seam)
		var declarationsByLabel = [String: [CaptureFold.Declaration]]()
		for parameter in signature.parameters {
			let declaration = if case let .deferred(isSendable) = parameter.deferral, autoclosureCallByLabel[parameter.property.label] == nil {
				CaptureFold.Declaration(
					property: Property(
						label: parameter.property.label,
						typeDescription: .simple(
							name: isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType,
							generics: [parameter.property.typeDescription],
						),
					),
					instanceProperty: parameter.property,
					declaringType: nil,
					declarationLocation: nil,
				)
			} else {
				CaptureFold.Declaration(
					property: parameter.property,
					instanceProperty: parameter.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding,
					declaringType: nil,
					declarationLocation: nil,
				)
			}
			declarationsByLabel[parameter.property.label, default: []].append(declaration)
		}
		return declarationsByLabel
	}
}

extension WorldCaptureFold {
	/// What a fold reads of the places a call's fills fill, found once for the module however many roots' worlds hold the
	/// call: a call's scope record, which every world of the module made from one frozen map shares, names the call, and
	/// neither the place graph of the call nor the fields of a place depend on the root or the path to the call.
	///
	/// Memory: one place query per call met, and the fields of each place met.
	struct CallPlaces {
		init() {}

		/// The fields of `holes`, the places one fill of the call of `caller` fills, that are wrappers not `Sendable`: each
		/// field once, in the order of the places, since a fill that stands for many places binds the same field for most of
		/// them. A call's place graph holds no case, so no other route to a place declares a field's label.
		mutating func fillFields(ofHoles holes: [SeamSignature.Hole], filledBy caller: ConstructionScope) -> [CaptureFold.Declaration] {
			let key = FillKey(call: ObjectIdentifier(caller.identity), site: holes[0].site, placeCount: holes.count)
			if let fields = fieldsByFill[key] {
				return fields
			}
			var fields = [CaptureFold.Declaration]()
			var fieldsMet = Set<CaptureFold.Declaration>()
			for hole in holes {
				for field in fillFields(ofHole: hole) where fieldsMet.insert(field).inserted {
					fields.append(field)
				}
			}
			fieldsByFill[key] = fields
			return fields
		}

		/// The fields of `hole` that are wrappers not `Sendable`, which the call of `caller` fills.
		private func fillFields(ofHole hole: SeamSignature.Hole) -> [CaptureFold.Declaration] {
			var fields = [CaptureFold.Declaration]()
			for field in hole.fields where field.property.propertyType.isNonSendableWrapper {
				fields.append(CaptureFold.Declaration(property: field.property, instanceProperty: field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding, declaringType: field.declaringType, declarationLocation: field.declarationLocation))
			}
			GenerationWork.record(1, by: .findingFillRouteWrappers)
			return fields
		}

		/// A call, by its scope record, and one of its fills, by the place it is the fill of, which comes first among the
		/// places it fills, and how many those are.
		private struct FillKey: Hashable {
			let call: ObjectIdentifier
			let site: SeamSignature.Hole.Site
			let placeCount: Int
		}

		private var fieldsByFill = [FillKey: [CaptureFold.Declaration]]()
	}
}
