import Foundation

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
	// MARK: Checking every read

	/// The body of class `owner` that encloses `body`: what `typeLookUp` finds in `body`'s class is declared in `body`
	/// itself, and what it finds in the class that declares `body`'s function (`computePlacement`) is declared in the
	/// body of that class `body` is nested in: the root's, or, where a loop's functions are nested as the path key nests
	/// them (`declaresLoopMembersAsThePathKeyDoes`), the nearest enclosing body of that class.
	/// The walk never stops at the root short of `owner`: `owner` is `body`'s class or reached from it through
	/// `placementOwner` (`typeLookUp`), and `computePlacement` places a nested component only where every call from outside
	/// it is in one class's body, the `placementOwner` it records, so every body of the component, called from that class's
	/// bodies or from its own members', has a body of `placementOwner` above it.
	func instance(ofClass owner: Int, enclosing body: Int) -> Int {
		var place = body
		while classByBody[place] != owner, place != 0 {
			place = bodies[place].parent
		}
		return place
	}

	/// What the type key's `declaration`, which `typeLookUp` found in the class of `body`, holds in `body`, as a path
	/// declaration.
	func evaluate(_ declaration: TypeDeclaration, inBody body: Int) -> PathValue {
		var declaration = declaration
		var body = body
		// A read that is no cycle parameter is what the call passes: the declaration the caller's class sees.
		while case let .read(owner, label) = declaration, !bodies[instance(ofClass: owner, enclosing: body)].cycleParameterLabels.contains(label) {
			let place = instance(ofClass: owner, enclosing: body)
			let parent = bodies[place].parent
			// A call that passes `nil` for the label (`labelsPassedNilByCall`) hands the parameter no declaration.
			guard labelsPassedNilByCall[[parent, bodies[place].position]]?.contains(label) != true else { return PathValue.none }
			declaration = typeLookUp(label, inClass: classByBody[parent], before: bodies[place].position)
			body = parent
		}
		switch declaration {
		case .none:
			return PathValue.none
		case let .statement(owner, index):
			return .statement(body: instance(ofClass: owner, enclosing: body), index: index)
		case let .forwarded(owner, label):
			return .forwarded(body: instance(ofClass: owner, enclosing: body), label: label)
		case let .read(owner, label):
			return normalized(.cycleParameter(body: instance(ofClass: owner, enclosing: body), label: label))
		}
	}

	/// `value`, a cycle parameter replaced by what every call of its function passes it, where every call passes one value.
	/// `readingNilBindings` reads a binding to `nil` as `nil`; a rename's look-up of its fulfilling label keeps the binding,
	/// whose declared type the rename's check reads, as the path key's rename reads the same binding.
	func normalized(_ value: PathValue, readingNilBindings: Bool = true) -> PathValue {
		if case let .cycleParameter(body, label) = value, let passed = normalizedCycleParameters[body]?[label] {
			passed
		} else if readingNilBindings, case let .statement(body, index) = value, case let .alias(record) = bodies[body].statements[index], record.bindsNil {
			// A binding to `nil` that reads nothing is read as `nil`, as the path key reads a label no declaration answers.
			PathValue.none
		} else {
			value
		}
	}

	mutating func normalizeCycleParameters() {
		for body in bodies.indices.dropFirst() {
			guard let record = bodies[body].record else { continue }
			if variantBodies.contains(body) {
				// A variant of the per-type plan is called only by closing statements, each passing every cycle parameter, or
				// passing nothing for one its function captures, which holds the root's statement every call passes
				// (`rootStatementsCapturedByVariants()`).
				for (label, position) in rootStatementsCapturedByVariant[body] ?? [:] {
					normalizedCycleParameters[body, default: [:]][label] = .statement(body: 0, index: position)
				}
				let calls = closersByTarget[body] ?? []
				for label in bodies[body].cycleParameterLabels.sorted() where rootStatementsCapturedByVariant[body]?[label] == nil {
					let values = calls.map { normalized(closerValue(of: label, closing: $0, onPlace: body)) }
					if let first = values.first, values.allSatisfy({ $0 == first }) {
						normalizedCycleParameters[body, default: [:]][label] = first
					}
				}
				continue
			}
			// The call passes each cycle parameter one argument of its label (`ScopeGenerator.cycleParameterReads`).
			for argument in record.callCycleArguments {
				// A call that passes `nil` for the label (`labelsPassedNilByCall`) hands the parameter no declaration, whatever a
				// look-up where it is made finds, as `evaluate(_:inBody:)` and `resolution(of:atPlace:edge:)` read it.
				func passed(atEdge edge: (parent: Int, position: Int)) -> PathValue {
					labelsPassedNilByCall[[edge.parent, edge.position]]?.contains(argument.label) == true ? PathValue.none : normalized(pathValue(of: argument, inBody: edge.parent, before: edge.position))
				}
				let first = passed(atEdge: (bodies[body].parent, bodies[body].position))
				var values = [first]
				for edge in bodies[body].otherEdges {
					values.append(passed(atEdge: edge))
				}
				for closer in closersByTarget[body] ?? [] {
					values.append(normalized(closerValue(of: argument.label, closing: closer, onPlace: body)))
				}
				if values.allSatisfy({ $0 == first }) {
					normalizedCycleParameters[body, default: [:]][argument.label] = first
				}
			}
		}
	}

	/// Whether every read of every place reads in the type key's code the declaration it reads in the path key's.
	mutating func checkEveryRead() -> Bool {
		normalizeCycleParameters()
		return everyReadChecks()
	}

	/// `checkEveryRead()` past normalizing the cycle parameters, which mutates nothing: a mutating function copies the whole
	/// layout for each closure it makes over `self`.
	private func everyReadChecks() -> Bool {
		// Which reads of each statement are `nil` in every member of its class, asked once per class and statement rather
		// than once per member and read: the answer is the class's, and asking it for every read copied the statement's
		// record again for each.
		var nilReadsByStatement = [NilReadsKey: [Bool]]()
		// The spelling of each declaration's type, which a text place's reads compare, asked once per declaration: asking it
		// for every read copied the declaring statement's record again for each.
		var spellings = TypeSpellings()
		// The module's pass of rows checks no call its root makes: each world checks its own calls of the rows.
		for body in bodies.indices where !(isModulePass && body == 0) && skeletonsByBody[body] == nil {
			let owner = classByBody[body]
			let statements = bodies[body].statements
			if let record = bodies[body].record {
				let key = NilReadsKey(owner: owner, statement: -1)
				let isNil = nilReadsByStatement[key] ?? argumentsNilAtEveryMember(owner: owner, count: record.arguments.count)
				nilReadsByStatement[key] = isNil
				for (position, argument) in record.arguments.enumerated() where record.argumentValues[position] == nil {
					guard checkRead(argument, inBody: body, before: statements.count, owner: owner, isNilAtEveryMember: isNil[position]) else { return zzTraceFalse(#fileID, #line) }
				}
			}
			for (index, statement) in statements.enumerated() {
				switch statement {
				case let .inline(record):
					let key = NilReadsKey(owner: owner, statement: index)
					let isNil = nilReadsByStatement[key] ?? readsNilAtEveryMember(owner: owner, statementAt: index, count: record.arguments.count) { statement in
						guard case let .inline(record) = statement else { return zzTraceNil(#fileID, #line) }
						return record.arguments
					}
					nilReadsByStatement[key] = isNil
					for position in record.arguments.indices where record.argumentValues[position] == nil {
						guard checkRead(record.arguments[position], inBody: body, before: index, owner: owner, isNilAtEveryMember: isNil[position]) else { return zzTraceFalse(#fileID, #line) }
					}
				case let .alias(record):
					let key = NilReadsKey(owner: owner, statement: index)
					let isNil = nilReadsByStatement[key] ?? readsNilAtEveryMember(owner: owner, statementAt: index, count: record.listedReads.count) { statement in
						guard case let .alias(record) = statement else { return zzTraceNil(#fileID, #line) }
						return record.listedReads
					}
					nilReadsByStatement[key] = isNil
					// A read that is `nil` at every member checks; any other reads in the type key's code the declaration it reads
					// in the path key's, of the type spelled alike there. The engine adds `.instance` only to the reads it spells,
					// so where two places of one function hand it a value and its `LazilyInstantiated`, the merged function's
					// wrapper would reach the text unread. The types are compared by exact spelling (`any P` and `P`,
					// `Optional<X>` and `X?`, differ), which is what text copied as written needs: a looser match would only share
					// more places, never one the copy reads alike.
					for position in record.listedReads.indices where !isNil[position] {
						let read = record.listedReads[position]
						let expected = normalized(pathValue(of: read, inBody: body, before: index))
						// A read of the statement's own label is its own initializer's, which its declaration does not hide: a text
						// place that builds the root's type again and hands it the label's declaration above it reads that one, as
						// the path key's look-up climbs past the statement.
						let declaration = typeLookUp(read.label, inClass: owner, before: index, readByStatementsOwnInitializer: read.label == record.property.label)
						guard normalized(evaluate(declaration, inBody: body)) == expected else { return zzTraceFalse(#fileID, #line) }
						// The values are equal, so a receiver that declares the read optional reads a declaration of its optional
						// type as the path key's code reads the value, or `nil` where that code has no declaration.
						let spelling = spellings.spelling(of: declaration, label: read.label, in: self)
						let expectedSpelling = spellings.spelling(of: expected, label: read.label, in: self)
						let receivedType = read.property.typeDescription
						guard spelling == expectedSpelling || (receivedType.isOptional && spelling == receivedType.asSource && (expectedSpelling == nil || expectedSpelling == receivedType.unwrapped.asSource)) else { return zzTraceFalse(#fileID, #line) }
					}
					guard let fulfillingProperty = record.fulfillingProperty else { continue }
					let expected = normalized(lookUp(fulfillingProperty.label, inBody: body, before: index), readingNilBindings: false)
					let declaration = typeLookUp(fulfillingProperty.label, inClass: owner, before: index, readByStatementsOwnInitializer: true)
					// A rename only if available whose look-up finds no declaration that provides a form it reads, where the path key
					// finds none either, is bound to `nil` (`spelledStatement(_:inClass:at:)`).
					if record.textBoundToNil != nil,
					   Self.givesRenameNoValue(declaration == .none ? nil : type(of: declaration, label: fulfillingProperty.label), renaming: fulfillingProperty),
					   Self.givesRenameNoValue(expected == .none ? nil : type(of: expected, label: fulfillingProperty.label), renaming: fulfillingProperty)
					{
						continue
					}
					// A rename only if available binds an optional, from a value or from `nil`, whichever it is handed: where the
					// class's function takes the fulfilling label as an optional parameter, each call passing its own answer, a
					// member whose call passes `nil` or a declaration of the unwrapped type reads what the parameter holds, the
					// value the path key's rename binds there, wrapped as the optional the rename declares.
					guard normalized(evaluate(declaration, inBody: body), readingNilBindings: false) == expected,
					      let typeModeType = type(of: declaration, label: fulfillingProperty.label),
					      Self.renameReads(expected: expected, ofType: type(of: expected, label: fulfillingProperty.label), throughParameterOfType: typeModeType, declaration: declaration, bindingOptional: record.property.typeDescription.isOptional)
					else { return zzTraceFalse(#fileID, #line) }
				case let .function(record, _):
					// What its statement lists is read here; what it hands the function for the labels the function takes from its
					// callers (`labelsTakenFromCallers(byCallingFunctionOf:)`) is what the function's own calls are checked to pass
					// (`checkCall`), each read where the statement is (`evaluate(_:inBody:)`); its own statements are its body's,
					// checked as every body's are.
					let key = NilReadsKey(owner: owner, statement: index)
					let isNil = nilReadsByStatement[key] ?? readsNilAtEveryMember(owner: owner, statementAt: index, count: record.listedReads.count) { statement in
						guard case let .function(record, _) = statement else { return zzTraceNil(#fileID, #line) }
						return record.listedReads
					}
					nilReadsByStatement[key] = isNil
					for position in record.listedReads.indices {
						guard checkRead(record.listedReads[position], inBody: body, before: index, owner: owner, isNilAtEveryMember: isNil[position]) else { return zzTraceFalse(#fileID, #line) }
					}
				case let .built(child):
					// A place that declares only its function makes no call of it: its closers' calls are checked.
					guard bodies[child].record?.declaresOnlyItsFunction == true || checkCall(of: child, from: body, at: index, closer: nil) else { return zzTraceFalse(#fileID, #line) }
				case let .closer(record, target):
					guard checkCall(of: target, from: body, at: index, closer: record) else { return zzTraceFalse(#fileID, #line) }
				}
			}
		}
		return true
	}

	/// Whether a rename reads, through the type key's declaration of its fulfilling label, the value its path key reads:
	/// one of the same type, or, for a rename only if available (`bindingOptional`) whose class's function takes the label
	/// as an optional parameter (`.read`), `nil` or a declaration of the parameter's unwrapped type, which the call passes.
	static func renameReads(expected: PathValue, ofType pathType: TypeDescription?, throughParameterOfType typeModeType: TypeDescription, declaration: TypeDeclaration, bindingOptional: Bool) -> Bool {
		if let pathType, typeModeType.asSource == pathType.asSource {
			return true
		}
		guard bindingOptional, case .read = declaration, typeModeType.isOptional else { return zzTraceFalse(#fileID, #line) }
		guard let pathType else { return expected == .none }
		return typeModeType.unwrapped.asSource == pathType.asSource
	}

	/// A class's statement at `statement`, or -1 for the arguments of the class's own place.
	struct NilReadsKey: Hashable {
		let owner: Int
		let statement: Int
	}

	/// The spelling of the type of each declaration a text place's reads compare, by the declaration and the label read.
	struct TypeSpellings {
		private var byTypeDeclaration = [TypeDeclarationRead: String?]()
		private var byPathValue = [PathValueRead: String?]()

		/// The spelling of the type of `declaration` in the type key's code, read as `label`.
		mutating func spelling(of declaration: TypeDeclaration, label: String, in layout: TypeKeyLayout) -> String? {
			let key = TypeDeclarationRead(declaration: declaration, label: label)
			if let known = byTypeDeclaration[key] {
				return known
			} else {
				let spelling = layout.type(of: declaration, label: label)?.asSource
				byTypeDeclaration[key] = spelling
				return spelling
			}
		}

		/// The spelling of the type of `value` in the path key's code, read as `label`.
		mutating func spelling(of value: PathValue, label: String, in layout: TypeKeyLayout) -> String? {
			let key = PathValueRead(value: value, label: label)
			if let known = byPathValue[key] {
				return known
			} else {
				let spelling = layout.type(of: value, label: label)?.asSource
				byPathValue[key] = spelling
				return spelling
			}
		}

		private struct TypeDeclarationRead: Hashable {
			let declaration: TypeDeclaration
			let label: String
		}

		private struct PathValueRead: Hashable {
			let value: PathValue
			let label: String
		}
	}

	/// Whether each of the `count` arguments of the place of `owner`'s class is `nil` in every member of the class; none is
	/// for the root's body.
	func argumentsNilAtEveryMember(owner: Int, count: Int) -> [Bool] {
		guard owner != 0 else { return Array(repeatedly: false, count: count) }
		GenerationWork.record(membersByClass[owner].count, by: .checkingReadsAtEveryMember)
		var isNil = Array(repeatedly: true, count: count)
		for member in membersByClass[owner] {
			guard let record = bodies[member].record else { return Array(repeatedly: false, count: count) }
			for position in isNil.indices where record.arguments[position].source != .nil {
				isNil[position] = false
			}
		}
		return isNil
	}

	/// Whether each of the `count` reads `reads` lists of the statement at `index` is `nil` in every member of `owner`'s
	/// class, or of the root's body. Every member's statement at `index` is of one kind, since a class's key holds each
	/// statement's shape, which names its kind (`statementPart(_:parts:)`); `reads` answers `nil` for any other kind. Each
	/// member's statement is read once for all its reads, not once for each.
	func readsNilAtEveryMember(owner: Int, statementAt index: Int, count: Int, reads: (Statement) -> [PlaceRead]?) -> [Bool] {
		let members = owner == 0 ? [0] : membersByClass[owner]
		GenerationWork.record(members.count, by: .checkingReadsAtEveryMember)
		var isNil = Array(repeatedly: true, count: count)
		for member in members {
			guard let memberReads = reads(bodies[member].statements[index]) else { continue }
			for position in isNil.indices where memberReads[position].source != .nil {
				isNil[position] = false
			}
		}
		return isNil
	}

	func checkRead(_ read: PlaceRead, inBody body: Int, before index: Int, owner: Int, isNilAtEveryMember: Bool) -> Bool {
		guard !isNilAtEveryMember else { return true }
		let expected = normalized(pathValue(of: read, inBody: body, before: index))
		let declaration = typeLookUp(read.label, inClass: owner, before: index)
		let zzOK = normalized(evaluate(declaration, inBody: body)) == expected
		if !zzOK, ProcessInfo.processInfo.environment["ZZ_TRACE_NIL"] != nil {
			FileHandle.standardError.write(Data("ZZ checkRead \(read.label) body \(body) index \(index) owner \(owner) expected \(expected) got \(normalized(evaluate(declaration, inBody: body))) declaration \(declaration)\n".utf8)); for zzBody in [0, 1, 2, 3, 4, 5] where zzBody < bodies.count {
				FileHandle.standardError.write(Data("ZZ body \(zzBody): parent \(bodies[zzBody].parent) class \(classByBody[zzBody]) property \(String(describing: bodies[zzBody].record?.property)) statements \(bodies[zzBody].statements.map { zzStatement -> String in switch zzStatement { case let .function(r, _): return "function \(r.property.label) reads \(r.listedReads.map(\.label))"; case let .alias(r): return "alias \(r.property.label) reads \(r.listedReads.map(\.label))"; case let .closer(r, t): return "closer \(r.closedOnFunctionName) target \(t) args \(r.cycleArguments.map(\.label)) rebinds \(r.rebindsLoopMember)"; default: return String(String(describing: zzStatement).prefix(40)) } }) cycleParameters \(bodies[zzBody].cycleParameterLabels)\n".utf8))
			}
		}
		return zzOK
	}

	/// Whether the call of `place`'s function from the statement at `index` of `body` passes each parameter what the path
	/// key's call does. Every function is declared in the root's body (`computePlacement`), or in the body that
	/// declares the `_received` functions a loop's function calls, or, under `declaresLoopMembersAsThePathKeyDoes`, nested as
	/// the path key nests it, a cycle's functions included, where
	/// `nestingAsThePathKeyDoes` checks that each closing call's target is declared in a body enclosing the call; so a
	/// closing call captures what the path key's function captures.
	func checkCall(of place: Int, from body: Int, at index: Int, closer: ClosingPlaceRecord?) -> Bool {
		let callee = classByBody[place]
		let owner = classByBody[body]
		var siblingEdges: [(edge: (parent: Int, position: Int), sibling: (parent: Int, position: Int))]?
		if let closer, closesOnSibling(closer, from: body) {
			guard let edges = edgesOfSibling(place, closedOnBy: closer, from: body) else { return zzTraceFalse(#fileID, #line) }
			siblingEdges = edges
		}
		// A call that passes a name the mock root binds apart passes that name's declaration (`namesRead(byCallOf:)`).
		// So does a closer's, which reads it as its argument does (`namesRead(byCloserAt:)`).
		let namesRead = closer == nil ? namesRead(byCallOf: place, atEdge: (parent: body, position: index)) : namesRead(byCloserAt: CallSite(owner: body, index: index))
		for label in reads[membersByClass[callee][0]] where outcomes[callee][label] == .passed {
			// The nearest declaration of the label, which hides every one above it whatever its form. A nearest declaration
			// that provides no form of an optional parameter's type would read a receive beneath the call hidden from a
			// declaration above that provides it, which validation rejects (`HiddenReceivedProperty`).
			let declaration = typeLookUp(namesRead[label] ?? label, inClass: owner, before: index)
			let actual = normalized(evaluate(declaration, inBody: body))
			if labelsPassedNilByCall[[body, index]]?.contains(label) == true {
				// The call passes `nil` (`spelledArguments(toCallOf:inClass:at:)`), as the records answer the call: each read of
				// the parameter in the call's place reads `nil`, which `evaluate(_:inBody:)` checks.
				continue
			} else if let siblingEdges {
				// A member of a loop of builders calls a sibling's function: at each of its own places, the sibling its body's
				// own parent declares, which reads there what that parent holds before it. The closer passes what its function
				// was passed for the label, which each place's call passes from that same parent, or a declaration of its own.
				// A label the sibling's function takes as a cycle parameter is refused: no graph was found where a closer that
				// makes a loop member again passes it that way, so the records refuse such a call.
				guard !bodies[place].cycleParameterLabels.contains(label) else { return zzTraceFalse(#fileID, #line) }
				let readsOwnParameter = declaration == .read(owner: owner, label: label) && !bodies[body].cycleParameterLabels.contains(label)
				for pair in siblingEdges {
					let passed = readsOwnParameter ? normalized(resolution(of: label, atPlace: body, edge: pair.edge)) : actual
					guard passed == normalized(resolution(of: label, atPlace: place, edge: pair.sibling)) else { return zzTraceFalse(#fileID, #line) }
				}
			} else if closer == nil {
				// The call is an edge of the place: it passes what the place resolves the label to there.
				guard actual == normalized(resolution(of: label, atPlace: place, edge: (parent: body, position: index))) else { return zzTraceFalse(#fileID, #line) }
			} else if bodies[place].cycleParameterLabels.contains(label) {
				// A closer that makes a loop member again, passing no cycle argument of the label, calls the `_received`
				// function, which binds the label itself before its returned call (`CallingFunction.rebindings`): the call
				// passes nothing the body reads for it.
				guard closer?.rebindsLoopMember == true && closer?.cycleArguments.contains(where: { $0.label == label }) == false
					|| actual == normalized(closerValue(of: label, closing: (body: body, index: index), onPlace: place))
				else { return zzTraceFalse(#fileID, #line) }
			} else {
				// A closer that hands on what the place it calls was passed passes, beneath each edge of that place, what that
				// edge resolves the label to, which the call at the edge is checked for. A closer that passes anything else
				// passes a declaration between it and the place, which makes the label a cycle parameter of the place (the
				// branch above), so no graph of the suite or the fuzzer’s corpora reaches it: the root keeps the path key's body there rather than lay out a call
				// no test checks.
				// A `_received` function takes from its callers what the function it calls reads from above
				// (`labelsTakenFromCallers(byCallingFunctionOf:)`): its returned call, and a rebinding that makes its member
				// again, pass the declaration they see, which is checked against what the path key's call passes.
				guard passesOwnParameter(declaration, inBody: body, of: place)
					|| (callingFunction(ofClass: owner) != nil || callingFunction(ofClass: callee) != nil)
					&& actual == normalized(closerValue(of: label, closing: (body: body, index: index), onPlace: place))
				else { zzLog("handOn label \(label) body \(body) index \(index) place \(place) owner \(owner) callee \(callee) actual \(actual) placeCycleParameters \(bodies[place].cycleParameterLabels) declaration \(declaration)"); return zzTraceFalse(#fileID, #line) }
			}
		}
		return true
	}

	/// Whether `closer`, a statement of `body`, calls the function of a statement of the body that declares `body`'s own
	/// place: a member of a loop of builders calling a sibling's. Any other closer calls an enclosing place's function or a
	/// statement the view's key pins (`KeyedDeclaration.absolute`).
	func closesOnSibling(_ closer: ClosingPlaceRecord, from body: Int) -> Bool {
		// A call of a variant of the per-type plan is never resolved by name (`ClosingPlaceRecord.targetVariant`). A function
		// a place written as text declares is no place: its closers pass what it reads where it is declared, as any closer's
		// call is checked.
		guard bodies[body].callingFunction == nil, closer.targetVariant == nil, closer.rebindsLoopMember || enclosingFunction(named: closer.closedOnFunctionName, from: body) == 0, body != 0, case let .statement(declaringBody, _, _) = resolvedFunction(named: closer.closedOnFunctionName, from: body) else { return zzTraceFalse(#fileID, #line) }
		return declaringBody == bodies[body].parent
	}

	/// Where `closer`, a statement of `body` that calls a sibling's function (`closesOnSibling(_:from:)`), calls the function
	/// of `place`: each edge of `body` with the edge of `place` that the edge's parent declares under the name, which the
	/// closer calls beneath that edge. `nil` where an edge's parent declares no place of `place`'s view under it.
	func edgesOfSibling(_ place: Int, closedOnBy closer: ClosingPlaceRecord, from body: Int) -> [(edge: (parent: Int, position: Int), sibling: (parent: Int, position: Int))]? {
		var pairs = [(edge: (parent: Int, position: Int), sibling: (parent: Int, position: Int))]()
		for edge in bodies[body].edges {
			guard case let .statement(siblingBody, index, _) = resolvedFunction(named: closer.closedOnFunctionName, from: edge.parent),
			      siblingBody == edge.parent,
			      index < bodies[siblingBody].statements.count,
			      case let .built(sibling) = bodies[siblingBody].statements[index],
			      sibling == place
			else { return zzTraceNil(#fileID, #line) }
			pairs.append((edge, (siblingBody, index)))
		}
		return pairs
	}

	/// Whether `declaration`, which `typeLookUp` found in the class of `body`, holds there what the function of `place`, a
	/// view enclosing `body` along its first edges, was passed as its parameter of the label.
	func passesOwnParameter(_ declaration: TypeDeclaration, inBody body: Int, of place: Int) -> Bool {
		var declaration = declaration
		var body = body
		while case let .read(owner, label) = declaration {
			guard body != place else { return owner == classByBody[place] }
			guard !bodies[body].cycleParameterLabels.contains(label) else { return zzTraceFalse(#fileID, #line) }
			declaration = typeLookUp(label, inClass: classByBody[bodies[body].parent], before: bodies[body].position)
			body = bodies[body].parent
		}
		return zzTraceFalse(#fileID, #line)
	}
}

extension TypeKeyLayout {
	/// Whether a declaration of a rename's fulfilling label, of `type` (`nil` where there is none), gives a rename only if
	/// available of `fulfillingProperty` no value: an instantiator of any kind provides none of the forms the rename reads,
	/// so the walk binds the rename `nil` (`Property.formsReadByOnlyIfAvailableReceive`). A value or a lazy wrapper, a seam's
	/// deferred parameter's memo included, is left to the record's own text.
	static func givesRenameNoValue(_ type: TypeDescription?, renaming fulfillingProperty: Property) -> Bool {
		guard let type else { return true }
		switch type.propertyType {
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			return !ScopeGenerator.provides(Property(label: fulfillingProperty.label, typeDescription: type), aFormReadBy: fulfillingProperty)
		case .constant, .lazilyInstantiated, .sendableLazilyInstantiated:
			return zzTraceFalse(#fileID, #line)
		}
	}
}
