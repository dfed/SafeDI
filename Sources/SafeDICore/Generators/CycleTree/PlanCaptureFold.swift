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

/// The `@Sendable` captures of a root laid out from its per-type plan (`ScopeGenerator.NonSendableWrapperCapture`), found
/// by one fold over the plan's bodies and the calls between them, with no tree per path: a root whose screens open each
/// other has a number of paths that grows with every cycle, and a number of bodies and calls that does not.
///
/// Each body's tree is walked once, as today's capture walk walks a tree (`ScopeGenerator.planCaptureSummary(asBodyOf:answeredBy:callPaths:parameterLabelsOfSendableCalls:)`),
/// with each label the body reads from above declared by a marker outside every `@Sendable` function of the body. The walk
/// keeps the body's own captures, each read of a marker, with the outermost `@Sendable` function of the body around it,
/// and each call, with the `@Sendable` functions around its call place and what the call hands each label. The fold then
/// walks the states (body, label, the wrapper declaration that answers the label, the `@Sendable` function outside the
/// body that captures it), each once, from the calls whose call place hands a wrapper a scope of the calling body declares,
/// on through each call that hands the label on. A read of a label inside some `@Sendable` function that the declaration
/// is outside of is a capture, of the outermost such function.
///
/// What is reported is one capture per receive, wrapper and capturing function (`Projection`), where today's walk of a
/// tree per path reports one per chain of types that reaches the receive: the chain a capture names is the first a walk
/// of the bodies meets, depth first, each body's calls and reads in the order of their paths, which follow declaration
/// order, never the order the fold reaches states in. Holds the summaries until the fold returns.
enum PlanCaptureFold {
	/// A declaration as the fold sees it: one a scope of a body declares, which a call can hand the body it calls.
	struct Declaration: Hashable, Sendable {
		let property: Property
		/// The by-value property with which receivers read the instance of `property`, when it is lazily instantiated.
		let instanceProperty: Property?
		let declaringType: TypeDescription?
		let declarationLocation: Dependency.DeclarationLocation?

		/// Whether a receive of `unwrappedProperty`, or of its optional form, resolves to this declaration.
		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}
	}

	/// A `@Sendable` function a capture names: the property it builds and the type that declares that property, and, for a
	/// seam's `@Sendable` deferred parameter, the seam.
	struct Builder: Hashable, Sendable {
		let property: Property
		let declaringType: TypeDescription
		let seamType: TypeDescription?
	}

	/// A read, in a body, of a label the body reads from above.
	struct ReadFromAbove: Sendable {
		/// The property received: the fulfilling property for an aliased dependency, the declared property otherwise.
		let receivedProperty: Property
		/// Where the receiving dependency is declared.
		let declarationLocation: Dependency.DeclarationLocation?
		/// The types from the body's root to the receiver, outermost first.
		let chain: [TypeDescription]
		/// The path of the reading scope among `propertiesToGenerate` from the body's root down.
		let path: [Int]
		/// The outermost `@Sendable` function of the body that encloses the read, if any.
		let builder: Builder?
	}

	/// What a call place hands the body it calls for one label.
	enum HandedDeclaration: Sendable {
		/// A declaration a scope of the calling body declares, inside `depth` of the `@Sendable` functions around the call
		/// place.
		case declared(Declaration, depth: Int)
		/// What answers the label for the calling body itself: the calling body hands the label on.
		case handedOn
	}

	/// A call a body makes, at its call place.
	struct CallVisit: Sendable {
		/// The call place's path among `propertiesToGenerate` from the body's root down, which names the call (`VariantCall.path`).
		let path: [Int]
		/// The `@Sendable` functions of the calling body around the call, outermost first, the call place's own included.
		let builders: [Builder]
		/// The labels the call hands outside the call place's own function, the last of `builders`: those the called
		/// function takes as parameters a lazy cycle passes, where only the plan marks that function `@Sendable`, as a
		/// cycle does today. The call evaluates them at its place, inside a plain wrapper's closure, which captures nothing.
		let labelsOutsideOwnBuilder: Set<String>
		/// The types from the calling body's root to the scope that builds the call place, outermost first.
		let chain: [TypeDescription]
		/// What the call hands each label the call place receives and is handed a value of.
		let handed: [String: HandedDeclaration]

		/// The `@Sendable` functions around the place where the call evaluates what it hands `label`, outermost first.
		func builders(handing label: String) -> ArraySlice<Builder> {
			labelsOutsideOwnBuilder.contains(label) ? builders.dropLast() : builders[...]
		}
	}

	/// What the capture walk finds in one body.
	struct BodySummary: Sendable {
		/// The captures of wrappers a scope of the body declares, each with the path of the scope that reads it.
		var captures = [(capture: ScopeGenerator.NonSendableWrapperCapture, path: [Int])]()
		var readsFromAbove = [ReadFromAbove]()
		var calls = [CallVisit]()
	}

	/// What a capture is reported once for: the receive, the wrapper and the function that captures it.
	struct Projection: Hashable {
		let receivedProperty: Property
		let declarationLocation: Dependency.DeclarationLocation?
		let sendableBuilder: Property
		let sendableBuilderDeclaringType: TypeDescription
		let capturingSeamType: TypeDescription?
		let wrapperProperty: Property
		let wrapperDeclaringType: TypeDescription?
		let wrapperDeclarationLocation: Dependency.DeclarationLocation?

		init(_ capture: ScopeGenerator.NonSendableWrapperCapture) {
			receivedProperty = capture.receivedProperty
			declarationLocation = capture.declarationLocation
			sendableBuilder = capture.sendableBuilder
			sendableBuilderDeclaringType = capture.sendableBuilderDeclaringType
			capturingSeamType = capture.capturingSeamType
			wrapperProperty = capture.wrapperProperty
			wrapperDeclaringType = capture.wrapperDeclaringType
			wrapperDeclarationLocation = capture.wrapperDeclarationLocation
		}
	}

	/// The captures of the plan whose bodies' summaries are `summaries`, the root's own first, and whose bodies make
	/// `calls`, each naming the body it calls by its position in `summaries`: one per `Projection`, each with the chain
	/// of the first walk that meets it.
	static func captures(ofBodies summaries: [BodySummary], calls: [[VariantCall]]) -> [ScopeGenerator.NonSendableWrapperCapture] {
		guard !summaries.isEmpty else { return [] }
		// Each body's calls, reads and captures in the order of their paths, which a body's walk meets in the order its
		// generator builds its children.
		var calledBodyByPathByBody = [[[Int]: Int]]()
		var callVisitsByBody = [[CallVisit]]()
		var readsByLabelByBody = [[String: [ReadFromAbove]]]()
		var callsHandingOnLabelByBody = [[String: [Int]]]()
		var capturesByBody = [[(capture: ScopeGenerator.NonSendableWrapperCapture, path: [Int])]]()
		for (body, summary) in summaries.enumerated() {
			var calledBodyByPath = [[Int]: Int]()
			for call in body < calls.count ? calls[body] : [] {
				calledBodyByPath[call.path] = call.calledBody
			}
			calledBodyByPathByBody.append(calledBodyByPath)
			let callVisits = summary.calls.filter { calledBodyByPath[$0.path] != nil }.sorted { $0.path.lexicographicallyPrecedes($1.path) }
			callVisitsByBody.append(callVisits)
			var readsByLabel = [String: [ReadFromAbove]]()
			for read in summary.readsFromAbove.sorted(by: { $0.path.lexicographicallyPrecedes($1.path) }) {
				readsByLabel[read.receivedProperty.label, default: []].append(read)
			}
			readsByLabelByBody.append(readsByLabel)
			var callsHandingOnLabel = [String: [Int]]()
			for (index, call) in callVisits.enumerated() {
				for (label, handed) in call.handed.sorted(by: { $0.key < $1.key }) {
					switch handed {
					case .handedOn:
						callsHandingOnLabel[label, default: []].append(index)
					case .declared:
						break
					}
				}
			}
			callsHandingOnLabelByBody.append(callsHandingOnLabel)
			capturesByBody.append(summary.captures)
		}

		var captureByProjection = [Projection: ScopeGenerator.NonSendableWrapperCapture]()
		var projections = [Projection]()

		// A state of the walk: a body entered with no label of its own, or with a label a wrapper outside it answers.
		struct Context: Hashable {
			let label: String
			let wrapper: Declaration
			/// The outermost `@Sendable` function outside the body that encloses the body's call and not the wrapper.
			let builder: Builder?
		}
		struct State: Hashable {
			let body: Int
			let context: Context?
		}
		var visited = Set<State>()
		// The state each walked state was first reached from, and the types between the two, from which a capture's chain
		// is made only where one is reported: a chain kept per state would copy the path to every state.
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
		/// Keeps `capture`, found in the body of the state at `stateIndex` with its chain from that body's root, unless a
		/// capture of its projection was kept before. The chain from the plan's root is made only for a capture kept.
		func report(_ capture: ScopeGenerator.NonSendableWrapperCapture, foundInStateAt stateIndex: Int) {
			let projection = Projection(capture)
			guard captureByProjection[projection] == nil else { return }
			captureByProjection[projection] = capture.prefixingChain(with: chain(toState: stateIndex))
			projections.append(projection)
		}
		// Depth first, on an explicit stack: each body's reads and calls in the order of their paths, the subtree of a call
		// walked before the reads and calls after it, and a state walked at its first pop, so that the chain a capture keeps
		// is the first one a walk of the bodies in declaration order meets, never the order the fold reaches states in.
		enum Item {
			case state(State, parent: Int?, segment: [TypeDescription])
			case report(ScopeGenerator.NonSendableWrapperCapture, stateIndex: Int)
		}
		var stack: [Item] = [.state(State(body: 0, context: nil), parent: nil, segment: [])]
		var work = 0
		while let item = stack.popLast() {
			switch item {
			case let .report(capture, stateIndex):
				report(capture, foundInStateAt: stateIndex)
			case let .state(state, parent, segment):
				guard visited.insert(state).inserted else { continue }
				let stateIndex = parentByState.count
				parentByState.append(parent)
				segmentByState.append(segment)
				let body = state.body
				// The state's items, each with the path that orders it among the others.
				var items = [(path: [Int], item: Item)]()
				if let context = state.context {
					let reads = readsByLabelByBody[body][context.label, default: []]
					let callIndices = callsHandingOnLabelByBody[body][context.label, default: []]
					work += 1 + reads.count + callIndices.count
					for read in reads {
						guard let builder = context.builder ?? read.builder,
						      context.wrapper.provides(read.receivedProperty.asUnwrappedProperty)
						else { continue }
						items.append((read.path, .report(ScopeGenerator.NonSendableWrapperCapture(
							receivedProperty: read.receivedProperty,
							declarationLocation: read.declarationLocation,
							chain: read.chain,
							sendableBuilder: builder.property,
							sendableBuilderDeclaringType: builder.declaringType,
							capturingSeamType: builder.seamType,
							capturingFillSeamType: nil,
							capturingFillIsPassedOn: false,
							wrapperProperty: context.wrapper.property,
							wrapperDeclaringType: context.wrapper.declaringType,
							wrapperDeclarationLocation: context.wrapper.declarationLocation,
						), stateIndex: stateIndex)))
					}
					for index in callIndices {
						let call = callVisitsByBody[body][index]
						if let calledBody = calledBodyByPathByBody[body][call.path] {
							items.append((call.path, .state(
								State(body: calledBody, context: Context(label: context.label, wrapper: context.wrapper, builder: context.builder ?? call.builders(handing: context.label).first)),
								parent: stateIndex,
								segment: call.chain,
							)))
						}
					}
				} else {
					let captures = capturesByBody[body]
					let callVisits = callVisitsByBody[body]
					work += 1 + captures.count + callVisits.count
					for capture in captures {
						items.append((capture.path, .report(capture.capture, stateIndex: stateIndex)))
					}
					for call in callVisits {
						guard let calledBody = calledBodyByPathByBody[body][call.path] else { continue }
						items.append((call.path, .state(State(body: calledBody, context: nil), parent: stateIndex, segment: call.chain)))
						for (label, handed) in call.handed.sorted(by: { $0.key < $1.key }) {
							switch handed {
							case let .declared(declaration, depth):
								// Only a wrapper that is not `Sendable` can be captured.
								guard declaration.property.propertyType.isNonSendableWrapper else { continue }
								items.append((call.path, .state(
									State(body: calledBody, context: Context(label: label, wrapper: declaration, builder: call.builders(handing: label).dropFirst(depth).first)),
									parent: stateIndex,
									segment: call.chain,
								)))
							case .handedOn:
								break
							}
						}
					}
				}
				// A stable sort: items of one path keep the order they were made in.
				let ordered = items.enumerated().sorted { lhs, rhs in
					lhs.element.path.lexicographicallyPrecedes(rhs.element.path) || lhs.element.path == rhs.element.path && lhs.offset < rhs.offset
				}
				stack.append(contentsOf: ordered.reversed().map(\.element.item))
			}
		}
		GenerationWork.record(work, by: .foldingPlanCaptures)
		return projections.compactMap { captureByProjection[$0] }
	}

	/// One line per `Projection` of `captures`, sorted: what a test compares of two walks that report a capture once per
	/// chain and once per projection. Test only.
	static func projectionLines(of captures: [ScopeGenerator.NonSendableWrapperCapture]) -> [String] {
		Set(captures.map(Projection.init)).map { String(describing: $0) }.sorted()
	}
}

extension ScopeGenerator.NonSendableWrapperCapture {
	/// This capture, its chain beneath `prefix`: the types from the root to the body whose walk found it.
	fileprivate func prefixingChain(with prefix: [TypeDescription]) -> ScopeGenerator.NonSendableWrapperCapture {
		guard !prefix.isEmpty else { return self }
		return ScopeGenerator.NonSendableWrapperCapture(
			receivedProperty: receivedProperty,
			declarationLocation: declarationLocation,
			chain: prefix + chain,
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
