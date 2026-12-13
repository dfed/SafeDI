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

extension TypeKeyLayout {
	// MARK: Reading the path key's plan

	/// Reads the places of the root's body, `rootBody`, depth first; `false` where a place records nothing.
	/// Declares the root's body, whose first statements are `properties`, the declarations in scope before it.
	mutating func declareOuter(_ properties: [Property]) {
		bodies.append(Body(parent: -1, position: 0, record: nil, isInSendableFamily: false, domainLabels: [], outerView: [String: PathValue](), forwardedLabels: [], cycleParameters: []))
		for property in properties {
			bodies[0].positionsByLabel[property.label, default: []].append(bodies[0].statements.count)
			bodies[0].statements.append(.alias(AliasPlaceRecord(property: property, fulfillingProperty: nil, text: "")))
		}
		outerDeclarationCount = properties.count
	}

	/// Reads the root's body, after `declareOuter(_:)` declared it.
	mutating func read(_ rootBody: [GeneratedCode]) -> Bool {
		var viewsByKey = [ViewKey: Int]()
		let rootChildren = Self.statementCodes(of: rootBody)
		declareChildren(rootChildren, ofBody: 0)
		var frames = [(body: 0, children: rootChildren, records: [PlaceRecord]?.none, next: 0)]
		// Closers on the function of a statement the walk has not reached yet: a member of a loop of builders rebinds the
		// members declared after it in the loop's body.
		var closersOnLaterStatements = [(body: Int, position: Int, declaringBody: Int, index: Int, callsFunctionStatement: Bool)]()
		while let frame = frames.last {
			guard frame.next < frame.records?.count ?? frame.children.count else {
				frames.removeLast()
				continue
			}
			frames[frames.count - 1].next += 1
			let body = frame.body
			guard let record = frame.records.map({ $0[frame.next] }) ?? Self.record(of: frame.children[frame.next]) else { return false }
			// A statement of the root's body whose tree holds a place the type key cannot lay out, or a root function kept in
			// place, is the path key's: a body that holds one is refused, and its caller writes the path key's code. A closer
			// is never one: it lays out, and its code holds no root function.
			let keepsPathKeyCode = body == 0 && (!Self.laysOut(frame.children[frame.next]) || holdsKeptRootFunction(frame.children[frame.next]))
			let position = bodies[body].statements.count
			let statement: Statement
			switch record {
			case let .built(built):
				guard !keepsPathKeyCode else { return false }
				// A place that declares only its function, which a function after it calls (`declaresOnlyItsFunction`), is a view
				// as any place built by its function is, but no declaration of its label (`declareChildren`) and no call of its
				// function.
				guard !built.declaresOnlyItsFunction || built.hasFunction else { return false }
				if built.hasFunction {
					guard case let (domain, statementsOfBuilt)? = domainAndStatements(of: built) else { return false }
					let isInSendableFamily = built.isSendable || bodies[body].isInSendableFamily
					let isInsideDecoratedFunction = isInSendableFamily || bodies[body].isInsideDecoratedFunction
					// A closer passes the function it calls what that function reads, which the closer's body looks up outside
					// itself: the labels of the target's domain are this view's too.
					guard let closed = closedOnFunctions(of: domain, from: body) else { return false }
					let labels = domain.labels.union(closed.labels)
					// A view whose closers call a function declared outside it keeps the declarations themselves, but for a member of
					// a loop of builders whose closers call only its siblings (`KeyedDeclaration`).
					// A view inside a variant's body is keyed by kind too: a variant reads only its cycle parameters, at which
					// `lookUp` stops, and statements of the root's body, which a view keys as themselves, so no look-up from a
					// view inside it resolves past the variant's body to a declaration of the first call that gives the body its
					// parent; `variantsReadOnlyTheirCycleParameters` gives up on the layout otherwise.
					let keysByKind = closed.keysByKind
					var outerView = [String: KeyedDeclaration]()
					var resolvedOuterView = [String: PathValue]()
					if !built.labelsCallPassesNil.isEmpty {
						labelsPassedNilByCall[[body, position]] = built.labelsCallPassesNil
					}
					for label in labels {
						let resolved = built.labelsCallPassesNil.contains(label) ? PathValue.none : lookUp(label, inBody: body, before: position)
						resolvedOuterView[label] = resolved
						outerView[label] = keyed(resolved, label: label, byKind: keysByKind)
					}
					outerDeclarationsByEdge[[body, position]] = resolvedOuterView
					let key = ViewKey(
						node: shapeNumber(of: built),
						isInSendableFamily: isInSendableFamily,
						isInsideDecoratedFunction: isInsideDecoratedFunction,
						outerView: outerView,
						cycleArguments: built.callCycleArguments.map { keyed(pathValue(of: $0, inBody: body, before: position), label: $0.label, byKind: keysByKind) },
						closedOnStatements: closed.statementKeys,
						closedOnResolutions: closed.resolutions,
						wrapperValueTriedFirst: built.wrapperValueTriedFirst,
					)
					passedArgumentsByCall[[body, position]] = built.passedArguments
					if let view = viewsByKey[key] {
						bodies[view].otherEdges.append((parent: body, position: position))
						statement = .built(body: view)
					} else {
						let newBody = bodies.count
						bodies.append(Body(
							parent: body,
							position: position,
							record: built,
							isInSendableFamily: isInSendableFamily,
							domainLabels: labels,
							outerView: resolvedOuterView,
							forwardedLabels: Set(built.parameterProperties.map(\.label)),
							cycleParameters: built.cycleParameters,
						))
						bodies[newBody].isInsideDecoratedFunction = isInsideDecoratedFunction
						viewsByKey[key] = newBody
						statement = .built(body: newBody)
						if let row = built.row, let skeleton = prelaidRows?.skeletons[row] {
							// A row the module's pass laid out is read from what the pass read of it (`RowSkeleton`).
							bodies[newBody].positionsByLabel = skeleton.positionsByLabel
							bodies[newBody].positionsByDeclaredFunction = skeleton.positionsByDeclaredFunction
							declaredFunctionsByBody[newBody] = skeleton.declaredFunctions
							skeletonsByBody[newBody] = skeleton
							// A row read as a leaf is not read into: the classes beneath it are named from the pass's
							// (`readLeafDescendants()`).
							if rowsReadAsLeaves.contains(row) || readsRowAsCall(row) {
								leafBodies.insert(newBody)
							} else {
								frames.append((body: newBody, children: [], records: skeleton.children, next: 0))
							}
						} else {
							// `domainAndStatements(of:)` read them above, unless an earlier place of the node computed its domain.
							guard let children = statementsOfBuilt ?? Self.readChildStatements(of: built) else { return false }
							declareChildren(children.records.lazy.map(Optional.some), ofBody: newBody)
							frames.append((body: newBody, children: children.codes, records: children.records, next: 0))
						}
					}
				} else {
					guard built.children.isEmpty, built.cycleParameters.isEmpty else { return false }
					statement = .inline(built)
				}
			case let .closer(closer):
				// A call that makes a member of a loop again keeps its loop, which the root lays out only where the path key would
				// write it more than once. A seam call that makes its own member again is no closer here: it rebinds the member
				// in its alias's call written where its place is (`InPlaceCall`), so it counts for no loop, as 2.4.5 wrote it as
				// text the type key never read.
				if closer.rebindsLoopMember {
					loopRebindingBodies.insert(body)
				}
				if let index = closer.targetVariant {
					guard variants.indices.contains(index) else { return false }
					let variant = variants[index]
					// A call place of the per-type plan calls its variant's one function, declared in the root's body; the walk
					// reads the variant's body where it first reaches a call of it, so bodies are numbered as a walk of the
					// places would number them.
					let target: Int
					if let reached = variantBodiesByIndex[index] {
						target = reached
					} else {
						target = bodies.count
						bodies.append(Body(
							parent: body,
							position: position,
							record: variant.record,
							isInSendableFamily: variant.isInSendableFamily,
							domainLabels: [],
							outerView: [:],
							forwardedLabels: Set(variant.record.parameterProperties.map(\.label)),
							cycleParameters: variant.parameters,
						))
						bodies[target].isInsideDecoratedFunction = variant.isInSendableFamily || decoratedVariants?[index] == true
						variantBodiesByIndex[index] = target
						variantBodies.insert(target)
						guard let children = Self.readChildStatements(of: variant.record) else { return false }
						declareChildren(children.records.lazy.map(Optional.some), ofBody: target)
						frames.append((body: target, children: children.codes, records: children.records, next: 0))
					}
					statement = .closer(closer, target: target)
					recordCloser(closer, at: (body: body, index: position), closing: target)
				} else {
					// A closer that rebinds no member of a loop of builders calls the function of an enclosing place, the nearest of
					// its name, found without reading any body's statements. Where no enclosing place has the name, as a closer on a
					// twin's place in a mock, the name is resolved as Swift resolves it.
					let enclosing = closer.rebindsLoopMember ? 0 : enclosingFunction(named: closer.closedOnFunctionName, from: body)
					// The function a closing scope calls is the nearest of its name, as Swift resolves it: an enclosing place's, or,
					// for a member of a loop of builders, one a statement of an enclosing body declares.
					switch enclosing != 0 ? ResolvedFunction.enclosing(enclosing) : resolvedFunction(named: closer.closedOnFunctionName, from: body) {
					case let .enclosing(target):
						statement = .closer(closer, target: target)
						recordCloser(closer, at: (body: body, index: position), closing: target)
					case let .statement(declaringBody, index, _):
						if index < bodies[declaringBody].statements.count {
							guard case let .built(target) = bodies[declaringBody].statements[index] else { return false }
							statement = .closer(closer, target: target)
							recordCloser(closer, at: (body: body, index: position), closing: target)
						} else {
							statement = .closer(closer, target: 0)
							closersOnLaterStatements.append((body: body, position: position, declaringBody: declaringBody, index: index, callsFunctionStatement: false))
						}
					case let .callingFunction(declaringBody, index, _):
						// A member of a loop of builders made again in a `_received` function calls its own `_received` function,
						// which a statement of the body declaring the function declares (`CallingFunction.rebindings`).
						guard closer.rebindsLoopMember else { return false }
						if index < bodies[declaringBody].statements.count {
							guard case let .function(_, target) = bodies[declaringBody].statements[index] else { return false }
							statement = .closer(closer, target: target)
							recordCloser(closer, at: (body: body, index: position), closing: target)
						} else {
							statement = .closer(closer, target: 0)
							closersOnLaterStatements.append((body: body, position: position, declaringBody: declaringBody, index: index, callsFunctionStatement: true))
						}
					case let .inPlaceCall(call):
						// A member of a loop of builders whose sibling is a call written where its place is rebinds it around the
						// call's function, which the call names as its record does: a statement of the name's text.
						guard closer.rebindsLoopMember, closer.cycleArguments.isEmpty, closer.passedArguments.isEmpty, let text = Self.spelledRebinding(closer, callingInPlace: call) else { return false }
						statement = .alias(AliasPlaceRecord(property: closer.boundProperty, fulfillingProperty: nil, text: text, reads: []))
					case nil:
						// A fill's body laid out on its own that builds the call it fills again declares the call in its place
						// (`reenteredCalls`), where no function declared around it builds the call. A cycle argument the closer hands
						// under the name it reads is the nearest declaration, which the call's record reads where it is placed too.
						if !functionsDeclaredOutside.contains(closer.closedOnFunctionName), let call = reenteredCalls[closer.closedOnFunctionName], !closer.rebindsLoopMember, closer.cycleArguments.allSatisfy({ $0.argumentLabel == $0.label && $0.source == .binding(label: $0.label) }), closer.passedArguments.isEmpty {
							statement = .alias(call)
						} else {
							// A body laid out on its own closes on a place above it by name: the function declared around it for that
							// place (`functionsDeclaredOutside`), handing its cycle parameters what the closer reads where it is, as the
							// place's own call hands them its declarations. The reads are the statement's, so two closers alike in text
							// that read other declarations stay apart.
							guard !closer.rebindsLoopMember, closer.passedArguments.isEmpty, functionsDeclaredOutside.contains(closer.closedOnFunctionName) else { return false }
							let arguments = closer.cycleArguments.map { CallArgument(label: $0.argumentLabel, source: $0.source).spelled }
							statement = .alias(AliasPlaceRecord(property: closer.boundProperty, fulfillingProperty: nil, text: Self.spelledCall(ofFunctionNamed: closer.closedOnFunctionName, binding: closer.property, rebindingRenameAs: closer.rebindsRenameAs, triedFirst: closer.wrapperValueTriedFirst, isErased: closer.isErased, isExtension: closer.isExtension, handing: arguments, forwarding: closer.forwardedProperties, onOneLine: true), reads: closer.cycleArguments))
						}
					}
				}
			case let .alias(alias):
				// A seam call built by value, or in a wrapper that forwards nothing, is a statement written as text: it is refused
				// as a built place is.
				guard !keepsPathKeyCode else { return false }
				// A place written as text whose reads are not listed is never laid out by the type key, nor one that calls or
				// refers to a function it does not declare: two such places of one text can name different functions, which
				// no read tells apart. The labels it binds besides its own are declarations of its position, as its own is
				// (`declareChildren`).
				guard alias.listsItsReads, alias.calledFunctionNames.isEmpty else { return false }
				namesInScope.formUnion(alias.declaredFunctionNames)
				for name in alias.declaredFunctionNames {
					bodies[body].positionsByDeclaredFunction[name, default: []].append(position)
				}
				if let function = alias.function {
					// The function the place declares is a body of its own, read where the statement is, as a variant's body is
					// read where its first call is: the call it returns, its one statement. It is no view:
					// its name is the place's, so it is declared by its statement, never shared with another body's.
					guard alias.call == nil else { return false }
					let functionDomain = Self.domain(of: function)
					let functionBody = bodies.count
					bodies.append(Body(
						parent: body,
						position: position,
						record: nil,
						isInSendableFamily: function.isSendable || bodies[body].isInSendableFamily,
						domainLabels: functionDomain.labels,
						outerView: [:],
						forwardedLabels: Set(function.parameters.map(\.label)),
						cycleParameters: [],
					))
					bodies[functionBody].callingFunction = function
					bodies[functionBody].isInsideDecoratedFunction = function.isSendable || bodies[body].isInsideDecoratedFunction
					let functionRecords = (function.rebindings + [function.returnedCall]).map(PlaceRecord.closer)
					declareChildren(functionRecords.lazy.map(Optional.some), ofBody: functionBody)
					frames.append((body: functionBody, children: functionRecords.map { .place(PlacePlan(code: .empty, record: $0)) }, records: nil, next: 0))
					statement = .function(alias, body: functionBody)
				} else {
					statement = .alias(alias)
				}
			}
			bodies[body].statements.append(statement)
		}
		// A later statement is read as one at the closer's own position is: a place's function is a built place's, and a
		// `_received` function is a function statement's.
		for closer in closersOnLaterStatements {
			let statement = bodies[closer.declaringBody].statements[closer.index]
			let target: Int
			if closer.callsFunctionStatement {
				guard case let .function(_, function) = statement else { return false }
				target = function
			} else {
				guard case let .built(built) = statement else { return false }
				target = built
			}
			guard case let .closer(record, _) = bodies[closer.body].statements[closer.position] else { return false }
			bodies[closer.body].statements[closer.position] = .closer(record, target: target)
			recordCloser(record, at: (body: closer.body, index: closer.position), closing: target)
		}
		return true
	}

	/// Declares the statements of `body`, whose children are `children`: the positions of the labels each binds, which a look-up
	/// before any index of the body reads, so a look-up made from a statement after one the walk has not reached reads what
	/// it would once the walk reaches it; and the functions they declare, which a closer's function is resolved among.
	/// Records the closing statement at `site`, whose record is `record`, as a call of `target`'s function, with what it
	/// passes each label, which `closerValue(of:closing:onPlace:)` reads.
	private mutating func recordCloser(_ record: ClosingPlaceRecord, at site: (body: Int, index: Int), closing target: Int) {
		closersByTarget[target, default: []].append(site)
		var argumentsByLabel = [String: PlaceRead]()
		// Keyed by the parameter's label: an argument read by a name the mock root binds the label's form apart by
		// (`PlaceRead.label`) still passes the parameter of its own label.
		for argument in record.cycleArguments where argumentsByLabel[argument.argumentLabel] == nil {
			argumentsByLabel[argument.argumentLabel] = argument
		}
		cycleArgumentsByCloser[CallSite(owner: site.body, index: site.index)] = argumentsByLabel
	}

	mutating func declareChildren(_ children: [GeneratedCode], ofBody body: Int) {
		declareChildren(children.lazy.map(Self.record(of:)), ofBody: body)
	}

	/// Declares the statements of `body` from their records, `nil` for one that records nothing.
	mutating func declareChildren(_ records: some Sequence<PlaceRecord?>, ofBody body: Int) {
		let first = bodies[body].statements.count
		// The walk appends one statement per record, and a statement is large: room for exactly that many leaves no
		// doubling's spare room or freed buffers behind.
		bodies[body].statements.reserveCapacity(first + records.underestimatedCount)
		var functions = [String: DeclaredFunction?]()
		for (offset, record) in records.enumerated() {
			switch record {
			case let .built(built):
				if built.hasFunction, functions[built.functionName] == nil {
					functions[built.functionName] = .statement(index: first + offset, record: built)
				}
				// A place that declares only its function binds nothing: the statement after it declares its label.
				guard !built.declaresOnlyItsFunction else { continue }
			case let .alias(alias):
				// A function a place written as text declares, its `AliasPlaceRecord.function` included, is no closer's: no call that
				// closes a cycle calls a `_received` function. The function of a call written where its place is (`InPlaceCall`)
				// is a member of a loop of builders' rebinding's, which calls it by the name the call spells.
				for name in alias.declaredFunctionNames where functions[name] == nil {
					if let function = alias.function, name == function.name {
						functions[name] = .callingFunction(index: first + offset, function: function)
					} else if let call = alias.call, name == call.record.functionName {
						functions[name] = .inPlaceCall(call)
					} else {
						// A name the text declares is in scope as any other: no closer's function resolves past it.
						functions[name] = .some(nil)
					}
				}
				for name in alias.declaredFunctionNames {
					bodies[body].positionsByDeclaredFunction[name, default: []].append(first + offset)
				}
				for binding in alias.otherBindings {
					bodies[body].positionsByLabel[binding.label, default: []].append(first + offset)
				}
			case .closer, nil:
				break
			}
			guard let label = record.map(\.boundProperty.label) else { continue }
			bodies[body].positionsByLabel[label, default: []].append(first + offset)
		}
		declaredFunctionsByBody[body] = functions
	}

	/// A function a statement of a body declares that a closer's function can resolve to: a place's, at its index among the
	/// body's statements, or one a place written as text declares and the engine plans. A function only the text declares
	/// is `nil` in `declaredFunctionsByBody`.
	enum DeclaredFunction: Sendable {
		case statement(index: Int, record: BuiltPlaceRecord)
		/// The function a place written as text declares and the engine plans (`AliasPlaceRecord.function`), which only a
		/// member of a loop of builders made again in such a function calls (`CallingFunction.rebindings`).
		case callingFunction(index: Int, function: CallingFunction)
		/// The function of a call written where its place is (`InPlaceCall`), which the call names as its record does
		/// (`spelledInPlace(_:inClass:at:)`), so a rebinding of a member of a loop of builders calls it by that name.
		case inPlaceCall(InPlaceCall)

		/// The function as `resolvedFunction(named:from:)` finds it in `body`.
		func resolved(inBody body: Int) -> ResolvedFunction {
			switch self {
			case let .statement(index, record):
				.statement(body: body, index: index, record: record)
			case let .callingFunction(index, function):
				.callingFunction(body: body, index: index, function: function)
			case let .inPlaceCall(call):
				.inPlaceCall(call)
			}
		}
	}

	/// A function a closer calls: the function of an enclosing place's body, or the function a statement of an enclosing
	/// body declares, at its position in that body, which the walk may not have reached yet.
	enum ResolvedFunction {
		case enclosing(Int)
		case statement(body: Int, index: Int, record: BuiltPlaceRecord)
		case callingFunction(body: Int, index: Int, function: CallingFunction)
		case inPlaceCall(InPlaceCall)
	}

	/// What `function`, which a place written as text declares, looks up outside itself: what the call it returns reads
	/// that its parameters do not bind, and the name of the function it calls.
	static func domain(of function: CallingFunction) -> Domain {
		var domain = Domain()
		let closer = function.returnedCall
		let parameterLabels = Set(function.parameters.map(\.label)).union(function.rebindings.map(\.property.label))
		for read in closer.callSiteReads where !parameterLabels.contains(read.label) {
			domain.labels.insert(read.label)
		}
		// The call is of the loop member's own function, never a rebinding of a member; a call of a variant of the per-type
		// plan is never resolved by name (`ClosingPlaceRecord.targetVariant`).
		if closer.targetVariant == nil {
			domain.closedOnFunctionNames.insert(closer.closedOnFunctionName)
		}
		return domain
	}

	/// The body of the nearest enclosing place, from `body` outward, whose function is named `name`, or the root's body
	/// where none is.
	func enclosingFunction(named name: String, from body: Int) -> Int {
		var target = body
		while target != 0, bodies[target].record?.functionName != name {
			target = bodies[target].parent
		}
		return target
	}

	/// The function named `name` that code in `body` calls, as Swift resolves the name: from `body` outward, a function a
	/// statement of the body declares, at any position, since a local function is in scope throughout the body declaring
	/// it, then the body's own function. `nil` where no place's function has the name, or a place written as text declares
	/// it.
	func resolvedFunction(named name: String, from body: Int) -> ResolvedFunction? {
		var next: Int? = body
		while let body = next {
			// A name the body declares is found there: a place's function, or one a place written as text declares (`nil`).
			if case let .some(declared) = declaredFunctionsByBody[body]?[name] {
				return declared?.resolved(inBody: body)
			}
			if body == 0 {
				next = nil
			} else if bodies[body].record?.functionName == name {
				return .enclosing(body)
			} else {
				next = bodies[body].parent
			}
		}
		return nil
	}

	/// The labels the functions named `names` read outside them, which a place whose closers call them, made in `body`,
	/// passes them; and the keys of the statements declaring those that a statement of an enclosing body declares, and of
	/// each such function they call in turn, so two places share a view only where the loops they rebind are alike: each
	/// statement once, in the order the walk first reaches it, and the statement each name the walk resolves is, by that
	/// order. The keys hold each declaration by kind (`keysByKind`) where every name resolves to a statement of the body it
	/// is resolved from, called only by that statement's siblings' own statements, whose functions take no cycle
	/// parameters: a member of a loop of builders whose places' calls `checkCall` checks against each place's own body. `nil`
	/// where a place beneath one of them records nothing.
	mutating func closedOnFunctions(of placeDomain: Domain, from body: Int) -> (labels: Set<String>, statementKeys: [ClosedOnStatementKey], resolutions: [Int], keysByKind: Bool)? {
		let names = placeDomain.closedOnFunctionNames
		if placeDomain.loopMemberFunctionNames.isEmpty {
			// No closer beneath rebinds a member of a loop of builders, so each name is an enclosing place's function, which
			// keeps the declarations themselves (`KeyedDeclaration`), found without reading any body's statements; but where no
			// enclosing place has a name, as a closer on a twin's place in a mock, every name is resolved as Swift resolves it,
			// below.
			let targets = names.map { enclosingFunction(named: $0, from: body) }
			if !targets.contains(0) {
				var labels = Set<String>()
				for target in targets {
					labels.formUnion(bodies[target].domainLabels)
				}
				return (labels, [], Array(repeatedly: -1, count: names.count), names.isEmpty && !placeDomain.closesBeneathItsBody)
			}
		}
		let closesBeneathItsBody = placeDomain.closesBeneathItsBody
		var labels = Set<String>()
		var statements = [(body: Int, index: Int, record: BuiltPlaceRecord)]()
		var positionByStatement = [[Int]: Int]()
		var resolutions = [Int]()
		var keysByKind = !closesBeneathItsBody
		var pending = names.sorted().map { (name: $0, body: body) }
		while let next = pending.popLast() {
			switch resolvedFunction(named: next.name, from: next.body) {
			case let .enclosing(target):
				labels.formUnion(bodies[target].domainLabels)
				resolutions.append(-1)
				keysByKind = false
			case let .statement(declaringBody, index, record):
				if let position = positionByStatement[[declaringBody, index]] {
					resolutions.append(position)
					continue
				}
				guard let domain = domain(of: record) else { return nil }
				positionByStatement[[declaringBody, index]] = statements.count
				resolutions.append(statements.count)
				if declaringBody != next.body || domain.closesBeneathItsBody || !record.cycleParameters.isEmpty {
					keysByKind = false
				}
				labels.formUnion(domain.labels)
				statements.append((declaringBody, index, record))
				pending.append(contentsOf: domain.closedOnFunctionNames.sorted().map { (name: $0, body: declaringBody) })
			case let .callingFunction(declaringBody, _, function):
				// A `_received` function, which makes a loop's members again and then calls the member's function, is read as an
				// enclosing function is: the view passes it what it reads outside itself, and what the function it calls reads.
				let functionDomain = Self.domain(of: function)
				labels.formUnion(functionDomain.labels)
				resolutions.append(-1)
				keysByKind = false
				pending.append(contentsOf: functionDomain.closedOnFunctionNames.sorted().map { (name: $0, body: declaringBody) })
			case .inPlaceCall,
			     // A rebinding of the function of a call written where its place is is a statement of text
			     // (`spelledRebinding(_:callingInPlace:)`), as a closer on no place's function is.
			     nil:
				resolutions.append(-2)
			}
		}
		let shapeNumbers = statements.map { shapeNumber(of: $0.record) }
		let keys = zip(statements, shapeNumbers).map { statement, shapeNumber in
			var outerView = [String: KeyedDeclaration]()
			for label in labels {
				outerView[label] = keyed(lookUp(label, inBody: statement.body, before: statement.index), label: label, byKind: keysByKind)
			}
			return ClosedOnStatementKey(
				node: shapeNumber,
				isInSendableFamily: statement.record.isSendable || bodies[statement.body].isInSendableFamily,
				outerView: outerView,
				cycleArguments: statement.record.callCycleArguments.map { keyed(pathValue(of: $0, inBody: statement.body, before: statement.index), label: $0.label, byKind: keysByKind) },
			)
		}
		return (labels, keys, resolutions, keysByKind)
	}

	/// What `built`'s body looks up outside itself, or `nil` where a place beneath it records nothing. The plan nodes
	/// beneath it are computed first, each once, with a stack, since a plan can be as deep as the module has types.
	mutating func domain(of built: BuiltPlaceRecord) -> Domain? {
		domainAndStatements(of: built)?.domain
	}

	/// `domain(of:)`, with the statements of `built`'s body where the walk read them, for the statement that asked to read
	/// next. Each record's statements are read from its own children and held only while the walk's stack holds the record:
	/// records of one plan node can hold different children (a seam call's loop rebindings, a call's statements in place),
	/// so nothing read of one record answers for another, and nothing outlives the walk.
	mutating func domainAndStatements(of built: BuiltPlaceRecord) -> (domain: Domain, statements: ChildStatements?)? {
		if let domain = domainsByNode[built.node] {
			return (domain, nil)
		}
		var stack: [(record: BuiltPlaceRecord, statements: ChildStatements?)] = [(built, nil)]
		var statementsOfBuilt: ChildStatements?
		while case let (current, read)? = stack.last {
			guard domainsByNode[current.node] == nil else {
				stack.removeLast()
				continue
			}
			let statements: ChildStatements
			if let read {
				statements = read
			} else {
				guard let fresh = Self.readChildStatements(of: current) else { return nil }
				statements = fresh
				stack[stack.count - 1].statements = fresh
			}
			let children = statements.records
			let pending = children.compactMap { child -> BuiltPlaceRecord? in
				guard case let .built(childBuilt) = child, childBuilt.hasFunction, domainsByNode[childBuilt.node] == nil else { return nil }
				return childBuilt
			}
			guard pending.isEmpty else {
				stack.append(contentsOf: pending.lazy.map { ($0, nil) })
				continue
			}
			stack.removeLast()
			if stack.isEmpty {
				statementsOfBuilt = statements
			}
			let bound = Set(current.parameterProperties.map(\.label)).union(current.cycleParameters.map(\.label))
			var boundBefore = Set<String>()
			var domain = Domain()
			// A read of `nil` is in the domain too: the checks look up every label a function reads, whatever its places read.
			func lookUp(_ read: PlaceRead) {
				if !bound.contains(read.label), !boundBefore.contains(read.label) {
					domain.labels.insert(read.label)
				}
			}
			// A function a place of the body declares is resolved inside it (`resolvedFunction(named:from:)`), as its own is.
			var declaredNames = Set<String>()
			// Two pattern loops rather than one `switch`, whose binding copied each child's record.
			for case let .built(childBuilt) in children where childBuilt.hasFunction {
				declaredNames.insert(childBuilt.functionName)
			}
			for case let .alias(alias) in children where alias.function != nil {
				declaredNames.formUnion(alias.declaredFunctionNames)
			}
			func close(_ name: String, beneathTheBody: Bool, rebindsLoopMember: Bool) {
				if name != current.functionName, !declaredNames.contains(name) {
					domain.closedOnFunctionNames.insert(name)
					domain.closesBeneathItsBody = domain.closesBeneathItsBody || beneathTheBody
					if rebindsLoopMember {
						domain.loopMemberFunctionNames.insert(name)
					}
				}
			}
			for child in children {
				switch child {
				case let .built(childBuilt):
					childBuilt.callSiteReads.forEach(lookUp)
					if childBuilt.hasFunction, let childDomain = domainsByNode[childBuilt.node] {
						for label in childDomain.labels where !bound.contains(label) && !boundBefore.contains(label) {
							domain.labels.insert(label)
						}
						for name in childDomain.closedOnFunctionNames {
							close(name, beneathTheBody: true, rebindsLoopMember: childDomain.loopMemberFunctionNames.contains(name))
						}
					} else {
						childBuilt.constructionReads.forEach(lookUp)
					}
					if !childBuilt.declaresOnlyItsFunction {
						boundBefore.insert(childBuilt.property.label)
					}
				case let .closer(closer):
					closer.callSiteReads.forEach(lookUp)
					// A call of a variant passes what the variant reads as its cycle arguments, which the call site's reads hold.
					if closer.targetVariant == nil {
						close(closer.closedOnFunctionName, beneathTheBody: false, rebindsLoopMember: closer.rebindsLoopMember)
					}
					boundBefore.insert(closer.property.label)
				case let .alias(alias):
					if let fulfillingProperty = alias.fulfillingProperty, !bound.contains(fulfillingProperty.label), !boundBefore.contains(fulfillingProperty.label) {
						domain.labels.insert(fulfillingProperty.label)
					}
					alias.listedReads.forEach(lookUp)
					if let function = alias.function {
						// The function's call reads what its parameters do not bind outside it, as a place's function does.
						let closer = function.returnedCall
						let parameterLabels = Set(function.parameters.map(\.label)).union(function.rebindings.map(\.property.label))
						for read in closer.callSiteReads where !parameterLabels.contains(read.label) {
							lookUp(read)
						}
						// Each rebinding calls a member's function by name, as the returned call does
						// (`NodeRecords.rebindingRecord(of:property:closedOnFunctionName:cycleArguments:in:)`).
						for call in function.rebindings + [closer] where call.targetVariant == nil {
							close(call.closedOnFunctionName, beneathTheBody: true, rebindsLoopMember: call.rebindsLoopMember)
						}
					}
					boundBefore.insert(alias.property.label)
					boundBefore.formUnion(alias.otherBindings.map(\.label))
				}
			}
			current.constructionReads.forEach(lookUp)
			domainsByNode[current.node] = domain
		}
		return domainsByNode[built.node].map { ($0, statementsOfBuilt) }
	}

	/// The statements of the body of `built`'s function (`statementCodes(of:)`) and the record of each, or `nil` where one
	/// records nothing.
	static func readChildStatements(of built: BuiltPlaceRecord) -> ChildStatements? {
		let codes = statementCodes(of: built.children)
		var records = [PlaceRecord]()
		records.reserveCapacity(codes.count)
		for code in codes {
			guard let record = record(of: code) else { return nil }
			records.append(record)
		}
		return ChildStatements(codes: codes, records: records)
	}

	/// The statements of a plan node's function's body, and the record of each.
	struct ChildStatements {
		let codes: [GeneratedCode]
		let records: [PlaceRecord]
	}

	/// Whether the type key can lay out every place of `code`'s tree: each records what it builds, and each written as text
	/// lists its reads, binds no other label and names no function. Each place records it as it is built
	/// (`laysOut(placeRecordedAs:)`), so asking it reads no level beneath: a scope's code is shared by every place that
	/// holds it, so a walk of the tree read each level once per path to it.
	static func laysOut(_ code: GeneratedCode) -> Bool {
		code.isPlaceTheTypeKeyLaysOut
	}

	/// Whether the type key can lay out a place recorded as `record` and every place beneath it, from what each statement
	/// of its function's body recorded when it was built.
	static func laysOut(placeRecordedAs record: PlaceRecord) -> Bool {
		switch record {
		case let .built(built):
			built.children.allSatisfy(\.statementsAreLaidOutByTypeKey)
		case .closer:
			true
		case let .alias(alias):
			alias.listsItsReads && alias.calledFunctionNames.isEmpty
		}
	}

	/// Whether `code`, a statement of the root's body, holds a root function the path key keeps in place
	/// (`keptRootFunctionNames`).
	func holdsKeptRootFunction(_ code: GeneratedCode) -> Bool {
		!keptRootFunctionNames.isEmpty && RootFunctionHoisting.names(in: [code]).contains { keptRootFunctionNames.contains($0) }
	}

	/// The statements of a body whose children are `codes`: each child, or each place of a child that is places one after
	/// another, as a scope's payload bindings precede its place (`ScopeGenerator.valuesBindingPlaces`), each indented as
	/// the child is.
	static func statementCodes(of codes: [GeneratedCode]) -> [GeneratedCode] {
		// Most bodies hold no sequence of places, and keep their children as they are, with no copy.
		guard codes.contains(where: \.isSequenceOfRecordedPlaces) else { return codes }
		var statements = [GeneratedCode]()
		for code in codes {
			var indentations = [String]()
			var inner = code
			while case let .indented(wrapped, indentation) = inner.node {
				indentations.append(indentation)
				inner = wrapped
			}
			guard inner.isSequenceOfRecordedPlaces, case let .sequence(pieces) = inner.node else {
				statements.append(code)
				continue
			}
			for piece in pieces {
				statements.append(indentations.reversed().reduce(piece) { code, indentation in .indented(code, by: indentation) })
			}
		}
		return statements
	}

	/// The record of a place's code, as a body holds it: indented, around the place's plan.
	static func record(of code: GeneratedCode) -> PlaceRecord? {
		code.placeRecord
	}

	/// The property `statement` declares under `label`: its own, or, for a place written as text, one of the others it binds.
	func property(of statement: Statement, label: String) -> Property? {
		switch statement {
		case let .built(body):
			bodies[body].record?.property
		case let .inline(record):
			record.property
		case let .closer(record, _):
			record.boundProperty
		case let .alias(record),
		     let .function(record, _):
			record.property.label == label ? record.property : record.otherBindings.first { $0.label == label }
		}
	}

	// MARK: The path key's declarations

	/// The nearest declaration of `label` the path key's code sees before the statement at `index` of `body`.
	func lookUp(_ label: String, inBody body: Int, before index: Int) -> PathValue {
		lookUp(label, inBody: body, before: index, asksOtherCalls: true)
	}

	/// The nearest declaration of `label` the path key's code sees before the statement at `index` of `body`. Where
	/// `asksOtherCalls` is false, a statement still building the label stops a production climb whatever the other calls of
	/// the functions climbed see, which is what each of those calls is asked (`computeBuildingStatementStops()`).
	private func lookUp(_ label: String, inBody body: Int, before index: Int, asksOtherCalls: Bool) -> PathValue {
		var body = body
		var index = index
		// A variant of the per-type plan has no place of its own: once the climb leaves one that takes no parameter of the
		// label, a parameter of a body above it that is no variant answers nothing the variant's function sees, so the read
		// finds the root's statement, which every call of the variant sees (`variantsReadOnlyTheirCycleParameters`). A mock's
		// `T3` built again beneath the root's `T2`, whose record takes the root's `v1` as a captured parameter, read the `v1`
		// parameter of `T3`'s other variant in `v1`'s own tree, and the layout gave up.
		var hasLeftVariant = false
		while body != 0,
		      Self.lastPosition(in: bodies[body].positionsByLabel[label], before: index) == nil,
		      !bodies[body].forwardedLabels.contains(label),
		      !bodies[body].cycleParameterLabels.contains(label) || hasLeftVariant && !variantBodies.contains(body)
		{
			// In a mock's layout, a body that declares the label after the statement answers a read of it inside the body,
			// as the tree does (`bodyAnswers`): the declaration is not built yet, and hides every one above it, so the read
			// finds none. Production keeps climbing (`hidesDeclarationsAboveLaterOnes`).
			guard !hidesDeclarationsAboveLaterOnes || (bodies[body].positionsByLabel[label]?.last ?? index) <= index else { return .none }
			// The statement of the parent that builds the body declares the label, and hides every declaration above it while
			// it is being built: the walk passes `nil` to a read beneath it, as 2.4.5 does. A mock stops there always, and
			// production where every call of the functions beneath it leaves the label out too
			// (`computeBuildingStatementStops()`); elsewhere production climbs on.
			if bodies[bodies[body].parent].positionsByLabel[label]?.contains(bodies[body].position) ?? false {
				let stops = hidesDeclarationsAboveLaterOnes || !asksOtherCalls || labelsStoppingAtBuildingStatement?[body]?.contains(label) == true
				guard !stops else { return .none }
			}
			// The body's view resolved its domain's labels outside it when the walk reached it.
			if let resolved = bodies[body].outerView[label] {
				return resolved
			}
			hasLeftVariant = hasLeftVariant || variantBodies.contains(body)
			index = bodies[body].position
			body = bodies[body].parent
		}
		if let position = Self.lastPosition(in: bodies[body].positionsByLabel[label], before: index) {
			return .statement(body: body, index: position)
		} else if body == 0 {
			return .none
		} else if bodies[body].forwardedLabels.contains(label) {
			return .forwarded(body: body, label: label)
		} else {
			return .cycleParameter(body: body, label: label)
		}
	}

	/// The labels at which a production climb out of each body stops, at the statement of its parent that builds the body
	/// and declares the label (`labelsStoppingAtBuildingStatement`). A function a place beneath that statement makes or
	/// calls, whose record reads the label as `nil`, spells `nil` for all its calls, and the type key lays out every place
	/// of the function's type as one, so the climb stops only where every other call of each such function and of each
	/// place of its type leaves the label out too, whatever holds it: a call that sees a declaration of the label would
	/// read `nil` from the function's body, where 2.4.5 reads that declaration. Each call is asked with
	/// the plain stop, so a call beneath the same statement leaves the label out. A look-up made while the places are read,
	/// before every call is known, never stops there in production, as before; so a place whose view the walk resolves
	/// beneath such a statement climbs past it, and a layout that reads otherwise is refused (`checkEveryRead`).
	mutating func computeBuildingStatementStops() {
		guard !hidesDeclarationsAboveLaterOnes else { return }
		var work = bodies.count
		// The places of each type whose record reads a label as `nil`, as one group: the type key lays them out as one.
		var groups = [BuildingStatementGroup: [Int]]()
		for body in bodies.indices.dropFirst() {
			guard let record = bodies[body].record else { continue }
			for read in record.constructionReads where read.source == .nil {
				let group = BuildingStatementGroup(concreteType: record.concreteType, label: read.label)
				if groups[group]?.last != body {
					groups[group, default: []].append(body)
				}
			}
		}
		// Each group's calls that see a declaration of the label, asked once each, and where the group is reached from: each
		// of its places and the body of each closer that calls one.
		var reached = [[String: BuildingStatementCalls]](repeatedly: [:], count: bodies.count)
		for (group, places) in groups {
			var calls = Set<BuildingStatementSite>()
			for place in places {
				for call in bodies[place].edges.map({ BuildingStatementSite(body: $0.parent, index: $0.position) }) + (closersByTarget[place] ?? []).map({ BuildingStatementSite(body: $0.body, index: $0.index) }) {
					work += 1
					if lookUp(group.label, inBody: call.body, before: call.index, asksOtherCalls: false) != .none {
						calls.insert(call)
					}
				}
			}
			guard let site = calls.first else { continue }
			let seen: BuildingStatementCalls = calls.count == 1 ? .one(site) : .several
			for place in places {
				for reachingBody in [place] + (closersByTarget[place] ?? []).map(\.body) {
					reached[reachingBody][group.label] = reached[reachingBody][group.label].map { $0.joined(with: seen) } ?? seen
				}
			}
		}
		// Each body's reach is its own and its descendants', folded into its parent's, the smaller into the larger, from the
		// last body to the first (a body's parent comes before it).
		var stops = [Int: Set<String>]()
		for body in bodies.indices.dropFirst().reversed() {
			let parent = bodies[body].parent
			let ownSite = BuildingStatementSite(body: parent, index: bodies[body].position)
			// The call that makes the body, at the statement itself, leaves the label out by being made there.
			for (label, positions) in bodies[parent].positionsByLabel where positions.contains(bodies[body].position) {
				switch reached[body][label] {
				case nil:
					stops[body, default: []].insert(label)
				case let .one(site) where site == ownSite:
					stops[body, default: []].insert(label)
				case .one, .several:
					break
				}
			}
			guard parent > 0 else { continue }
			if reached[parent].count < reached[body].count {
				reached.swapAt(parent, body)
			}
			work += reached[body].count
			for (label, seen) in reached[body] {
				reached[parent][label] = reached[parent][label].map { $0.joined(with: seen) } ?? seen
			}
			reached[body] = [:]
		}
		GenerationWork.record(work, by: .findingStopsAtBuildingStatements)
		labelsStoppingAtBuildingStatement = stops
	}

	/// What `read`, made before the statement at `index` of `body`, reads in the path key's code.
	func pathValue(of read: PlaceRead, inBody body: Int, before index: Int) -> PathValue {
		switch read.source {
		case .nil:
			.none
		case .binding,
		     .lazyInstance,
		     .forwardedSpread,
		     .wrapper,
		     .optionalWrapper,
		     .spelledArgument:
			lookUp(read.label, inBody: body, before: index)
		}
	}

	/// The declaration the place whose function is `body` resolves `label` to where its first place is called from its
	/// parent (`resolution(of:atPlace:edge:)`). A variant of the per-type plan has no place of its own, so it resolves a
	/// label where its first call is made.
	func resolution(of label: String, atPlace body: Int) -> PathValue {
		// A variant reads only its cycle parameters (`variantsReadOnlyTheirCycleParameters`), and its body is read where its
		// first call is.
		if variantBodies.contains(body), bodies[body].cycleParameterLabels.contains(label), let firstCall = closersByTarget[body]?.first {
			closerValue(of: label, closing: firstCall, onPlace: body)
		} else {
			resolution(of: label, atPlace: body, edge: (parent: bodies[body].parent, position: bodies[body].position))
		}
	}

	/// The declaration the place of view `body` at `edge`, a statement of its parent that builds it, resolves `label` to:
	/// `.none` where that call passes `nil` for the label (`labelsPassedNilByCall`), whatever a look-up there finds, else
	/// what that binding passes a cycle parameter, else `.none` where every read of the label inside the view reads `nil`,
	/// else the nearest declaration at that binding, which every read of it inside the view resolves to. Whether every
	/// read is `nil` is the view's own, so the same at each of its edges: the view's key holds which of its labels resolve
	/// to none.
	func resolution(of label: String, atPlace body: Int, edge: (parent: Int, position: Int)) -> PathValue {
		if labelsPassedNilByCall[[edge.parent, edge.position]]?.contains(label) == true {
			.none
		} else if bodies[body].cycleParameterLabels.contains(label) {
			// A call that passes a name apart for the parameter (`namesRead(byCallOf:)`) names the parameter by its argument label.
			bodies[body].record.flatMap { record in record.callCycleArguments.first(where: { $0.label == label }) ?? record.callCycleArguments.first(where: { $0.argumentLabel == label }) }.map {
				cycleArgumentValue(of: nameSeen(by: $0, atEdge: edge) == $0.label ? $0 : PlaceRead(argumentLabel: $0.argumentLabel, label: $0.argumentLabel, property: Property(label: $0.argumentLabel, typeDescription: $0.property.typeDescription), source: .binding(label: $0.argumentLabel), staysOutsideSendableFunctions: $0.staysOutsideSendableFunctions), atEdge: edge)
			} ?? .none
		} else if escapingReads[body][label] == PathValue.none {
			.none
		} else {
			// The walk looked up each label the view reads outside it at each of its places (`outerDeclarationsByEdge`).
			outerDeclarationsByEdge[[edge.parent, edge.position]]?[label] ?? lookUp(label, inBody: edge.parent, before: edge.position)
		}
	}

	/// What the call at `edge` passes the cycle parameter `argument` holds, which the place's record made at its first call.
	/// A mock's place on a cycle serves every call of its variant from one function, and each call passes what is declared
	/// above it, as the walk does (`NodeRecords.init`, where a later caller's arguments are checked): where the first call
	/// passed `nil` because nothing above it declared the label yet, a later call, in the root's body or in a body built
	/// after a declaration of a form the parameter reads (a type built beneath the root's `t1Builder` when the root's own
	/// `t3` was built before it), passes that declaration.
	func cycleArgumentValue(of argument: PlaceRead, atEdge edge: (parent: Int, position: Int)) -> PathValue {
		guard argument.source == .nil, hidesDeclarationsAboveLaterOnes,
		      case let .statement(declaringBody, index) = lookUp(argument.label, inBody: edge.parent, before: edge.position),
		      let property = property(of: bodies[declaringBody].statements[index], label: argument.label),
		      ScopeGenerator.provides(property, aFormReadBy: argument.property)
		else { return pathValue(of: argument, inBody: edge.parent, before: edge.position) }
		return .statement(body: declaringBody, index: index)
	}

	/// What a view's key holds of `value`, the declaration outside it that `label` resolves to: the declaration itself, or,
	/// keyed `byKind`, whether there is one, and for one outside the root's body its kind and type.
	func keyed(_ value: PathValue, label: String, byKind: Bool) -> KeyedDeclaration {
		guard byKind else { return .absolute(value) }
		switch value {
		case .none:
			return .none
		case let .statement(body, index):
			return body == 0 ? .root(index: index) : .outside(kind: .statement, type: type(of: value, label: label)?.asSource)
		case .forwarded:
			return .outside(kind: .forwarded, type: type(of: value, label: label)?.asSource)
		case .cycleParameter:
			return .outside(kind: .cycleParameter, type: type(of: value, label: label)?.asSource)
		}
	}
}

/// The places of one type whose records read one label as `nil`, which the type key lays out as one
/// (`TypeKeyLayout.computeBuildingStatementStops()`).
private struct BuildingStatementGroup: Hashable {
	let concreteType: TypeDescription
	let label: String
}

/// A call of a place: the body it is made in and the index of its statement there.
private struct BuildingStatementSite: Hashable {
	let body: Int
	let index: Int
}

/// The calls, of the groups a body reaches, that see a declaration of a label: all at one site, or at several.
private enum BuildingStatementCalls {
	case one(BuildingStatementSite)
	case several

	func joined(with other: BuildingStatementCalls) -> BuildingStatementCalls {
		switch (self, other) {
		case let (.one(site), .one(otherSite)) where site == otherSite:
			.one(site)
		case (.one, .one), (.one, .several), (.several, .one), (.several, .several):
			.several
		}
	}
}
