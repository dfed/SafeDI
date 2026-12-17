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

import Foundation

extension TypeKeyLayout {
	// MARK: Reads

	/// The labels each place's function reads and does not bind, and where its reads escape it; `false` where they do not
	/// settle.
	mutating func computeReads() -> Bool {
		// Each pass recomputes, in reverse order, only a body one of whose children or closed-on targets changed since the
		// body was last computed: recomputing any other gives what it holds, so every pass ends as a pass over every body
		// would, at a cost that follows what changes.
		let dependents = dependentsOfBodies()
		postOrder = postOrderOfViews()
		reads = Array(repeatedly: [], count: bodies.count)
		valueReads = Array(repeatedly: [], count: bodies.count)
		guard settle(dependents: dependents, recompute: { layout, body in
			// A label's value flag travels the same edges between views as its read, filled by the same recompute: like the
			// reads, the flags only grow, and a flag reaches a view along a path of views no longer than the ones the reads
			// settle along, so `settle`'s bound of one pass per place holds for both.
			let bodyReads = layout.readsOfBody(body)
			guard bodyReads.reads != layout.reads[body] || bodyReads.valueReads != layout.valueReads[body] else { return false }
			layout.reads[body] = bodyReads.reads
			layout.valueReads[body] = bodyReads.valueReads
			GenerationWork.record(1 + bodyReads.valueReads.count, by: .settlingValueReadsOfViews)
			return true
		}) else { return false }
		escapingReads = Array(repeatedly: [String: PathValue](), count: bodies.count)
		for body in postOrder {
			escapingReads[body] = escapingReadsOfBody(body)
		}
		// A closer whose record passes a cycle argument `nil` (the path key's closer, made where the closing body declares the
		// label only after it) passes the label `nil`, though a declaration the type key's look-up finds sits above it: the
		// closing call hands the function no value of the label, as the path key's does.
		for body in bodies.indices {
			for case let (index, .closer(_, target)) in bodies[body].statements.enumerated() {
				for (label, argument) in cycleArgumentsByCloser[CallSite(owner: body, index: index)] ?? [:]
					where argument.source == .nil && bodies[target].cycleParameterLabels.contains(label)
				{
					labelsPassedNilByCall[[body, index], default: []].insert(label)
				}
			}
		}
		// A call of a view every read of whose label inside it reads `nil` passes the label `nil`, as the records answer it
		// (`resolution(of:atPlace:edge:)`), though a declaration of another form sits above the call. In a mock's layout, the
		// mocked type's own receive of the label hides the mock root's binding of it, which a sibling's call that receives the
		// label elsewhere still reads; in production, a receive only if available of another type than the declaration above
		// reads `nil`, while a place a cycle builds again, which reads the label nowhere, resolves it to that declaration. A
		// call no declaration sits above passes `nil` already, and stays a read the call's body escapes with.
		for body in bodies.indices {
			for case let (index, .built(child)) in bodies[body].statements.enumerated() {
				for (label, value) in escapingReads[child] where value == PathValue.none && lookUp(label, inBody: body, before: index) != PathValue.none {
					labelsPassedNilByCall[[body, index], default: []].insert(label)
				}
			}
		}
		requiredReads = Array(repeatedly: [], count: bodies.count)
		return settle(dependents: dependents, recompute: { layout, body in
			let required = layout.requiredReadsOfBody(body)
			guard required != layout.requiredReads[body] else { return false }
			layout.requiredReads[body] = required
			return true
		})
	}

	/// The bodies whose reads read each body's: the body holding it as a child, and each body holding a closer on it.
	func dependentsOfBodies() -> [[Int]] {
		var dependents = [[Int]](repeatedly: [], count: bodies.count)
		for body in bodies.indices.dropFirst() {
			for statement in bodies[body].statements {
				switch statement {
				case let .built(child),
				     let .function(_, child):
					dependents[child].append(body)
				case let .closer(_, target):
					dependents[target].append(body)
				case .inline, .alias:
					break
				}
			}
		}
		return dependents
	}

	/// Whether no variant of the per-type plan reads a declaration from above that it does not take as a cycle parameter,
	/// but a statement of the root's body: a variant has no place of its own, so every read it makes from above is one each
	/// call passes, one no declaration answers, which its body is built with `nil` for, or a statement of the root's body,
	/// which is on no cycle, so every call of the variant sees that one declaration. Its function captures such a statement
	/// where it is declared after it (`variantsCaptureTheRootStatementsTheyRead`).
	func variantsReadOnlyTheirCycleParameters() -> Bool {
		for variant in variantBodies {
			for (label, value) in escapingReads[variant] {
				if case .statement(0, _) = value {
					continue
				}
				if value != PathValue.none, ZZprints {
					ZZtext("READS body \(variant) \(bodies[variant].record?.property.asSource ?? "-") label \(label) value \(value) takes \(bodies[variant].cycleParameterLabels.sorted())")
					for (index, statement) in bodies[variant].statements.enumerated() {
						var text = "\(statement)"
						if case let .closer(record, target) = statement {
							ZZtext("CALL \(index) of body \(target) \(bodies[target].record?.property.asSource ?? "-") args \(record.cycleArguments.map { "\($0.argumentLabel)=\($0.label) \($0.source)" }) use \(record.reentryUse.map { "\($0)" } ?? "-") target takes \(bodies[target].cycleParameterLabels.sorted()) escaping \(escapingReads[target].keys.sorted())")
						}
						if text.contains(label) {
							let hits = text.components(separatedBy: label).dropLast().map { String($0.suffix(160)) }
							text = hits.joined(separator: " ## ")
							ZZtext("AT \(index) \(text.replacingOccurrences(of: "\n", with: " "))")
						}
					}
				}
			}
		}
		return variantBodies.allSatisfy { variant in
			escapingReads[variant].values.allSatisfy { value in
				if case let .statement(body, _) = value {
					body == 0
				} else {
					value == PathValue.none
				}
			}
		}
	}

	/// The views other than the root's, each after every view its body builds or, for a variant of the per-type plan, first
	/// calls: post-order of the view DAG. A closing statement of the path key's plan calls a body on its own path, which the
	/// walk has visited already.
	func postOrderOfViews() -> [Int] {
		var order = [Int]()
		var isVisited = [Bool](repeatedly: false, count: bodies.count)
		var frames = [(body: 0, next: 0)]
		isVisited[0] = true
		while let frame = frames.last {
			let statements = bodies[frame.body].statements
			guard frame.next < statements.count else {
				frames.removeLast()
				if frame.body != 0 {
					order.append(frame.body)
				}
				continue
			}
			frames[frames.count - 1].next += 1
			switch statements[frame.next] {
			case let .built(child),
			     let .closer(_, child),
			     let .function(_, child):
				if !isVisited[child] {
					isVisited[child] = true
					frames.append((body: child, next: 0))
				}
			case .inline,
			     .alias:
				break
			}
		}
		return order
	}

	/// How many places the views stand for, saturating at `Int.max`: each view stands for one place at each place of each
	/// body holding it.
	func placeCount() -> Int {
		Self.saturatingSum(placesByBody().dropFirst())
	}

	/// How many places each view stands for, saturating at `Int.max`; the root's body stands for one.
	func placesByBody() -> [Int] {
		var placesByBody = [Int](repeatedly: 0, count: bodies.count)
		placesByBody[0] = 1
		for body in postOrder.reversed() {
			placesByBody[body] = Self.saturatingSum(bodies[body].edges.map { placesByBody[$0.parent] })
		}
		return placesByBody
	}

	/// Whether the root lays out the loops of builders it holds: it holds none, or a class holding a member's view that wraps
	/// another member again stands for several places, which the path key would write once per path. A class's places do not
	/// depend on which places the walk keyed into one view, only on the path key's tree.
	func laysOutLoops() -> Bool {
		guard !loopRebindingBodies.isEmpty else { return true }
		let places = placesByBody()
		return loopRebindingBodies.contains { body in
			Self.saturatingSum(membersByClass[classByBody[body]].map { places[$0] }) > 1
		}
	}

	static func saturatingSum(_ counts: some Sequence<Int>) -> Int {
		var total = 0
		for count in counts {
			let (sum, overflow) = total.addingReportingOverflow(count)
			total = overflow ? Int.max : sum
		}
		return total
	}

	/// Runs passes over the views in post-order until no view changes, recomputing a view only where it is dirty: never
	/// computed, or a view it reads changed since. `recompute` returns whether the view changed. `false` where the passes
	/// do not settle within one pass per place, as many as the path key's per-place passes could take.
	mutating func settle(dependents: [[Int]], recompute: (inout TypeKeyLayout, Int) -> Bool) -> Bool {
		var dirty = [Bool](repeatedly: true, count: bodies.count)
		var anyDirty = true
		var passes = 0
		let (bound, overflow) = placeCount().addingReportingOverflow(2)
		let passBound = overflow ? Int.max : bound
		while anyDirty {
			anyDirty = false
			passes += 1
			guard passes <= passBound else { return false }
			for body in postOrder where dirty[body] {
				dirty[body] = false
				guard recompute(&self, body) else { continue }
				for dependent in dependents[body] {
					dirty[dependent] = true
					anyDirty = true
				}
			}
		}
		return true
	}

	/// The reads the call of `child`'s function from the statement at `index` of `body` makes there: what it passes the
	/// cycle parameters, which the view's key holds alike at each of its places, then the reads of what this call hands
	/// its passed arguments (`passedArguments(ofStatementAt:inBody:)`), which the key does not hold, so that a view standing
	/// for places of several parents, as a cycle's function entered from each parent's own route to a hole is, reads at
	/// each what that place's own call hands.
	func callSiteReads(ofCallOf child: Int, at index: Int, inBody body: Int) -> [PlaceRead] {
		(bodies[child].record?.callCycleArguments ?? []) + passedArguments(ofStatementAt: index, inBody: body).flatMap(\.value.reads)
	}

	/// The labels of `body`'s reads that some read inside it requires a value of, as a non-optional receive does.
	func requiredReadsOfBody(_ body: Int) -> Set<String> {
		if let skeleton = skeletonsByBody[body] {
			return skeleton.requiredReads
		}
		var required = Set<String>()
		func note(_ read: PlaceRead) {
			if !read.property.typeDescription.isOptional {
				required.insert(read.label)
			}
		}
		bodies[body].record?.constructionReads.forEach(note)
		for (index, statement) in bodies[body].statements.enumerated() {
			switch statement {
			case let .built(child):
				required.formUnion(bodies[child].record?.declaresOnlyItsFunction == true ? requiredReads[child].subtracting(bodies[child].cycleParameterLabels) : requiredReads[child])
				callSiteReads(ofCallOf: child, at: index, inBody: body).forEach(note)
			case let .inline(record):
				record.constructionReads.forEach(note)
			case let .closer(record, target):
				record.callSiteReads.forEach(note)
				required.formUnion(requiredReads[target])
			case let .alias(record):
				if let fulfillingProperty = record.fulfillingProperty, !fulfillingProperty.typeDescription.isOptional, !record.readsOnlyIfAvailable {
					required.insert(fulfillingProperty.label)
				}
				record.listedReads.forEach(note)
			case let .function(record, function):
				required.formUnion(requiredReads[function])
				record.listedReads.forEach(note)
			}
		}
		return required.intersection(reads[body])
	}

	/// Whether `body` binds `label` where a read of it does not reach outside the body: before `aliasIndex`, for a
	/// rename's read at that index, which reads its label before binding it (`let x = x`); anywhere in the body for every
	/// other read, which the tree answers inside the body even when the binding is still being built around it.
	func bodyAnswers(_ label: String, inBody body: Int, readByAliasAt aliasIndex: Int?) -> Bool {
		guard let aliasIndex else { return bodies[body].positionsByLabel[label] != nil }
		return Self.lastPosition(in: bodies[body].positionsByLabel[label], before: aliasIndex) != nil
	}

	/// The labels `body`'s statements read from outside it: each read the body does not answer (`bodyAnswers`), and those
	/// of them some read reads a value of, which a read whose source is `nil` does not. A label-keeping rename (`let x = x`)
	/// reads its label before binding it, so its read stays one from outside.
	func readsOfBody(_ body: Int) -> (reads: [String], valueReads: Set<String>) {
		if let skeleton = skeletonsByBody[body] {
			// A row the module's pass laid out lists no source of its reads: each counts as reading a value. A deliberate
			// gap from the closer filter in `escapingReadsOfBody`, which reads these value reads, stated there too: no closer
			// can target such a row. Rows serve mock worlds only (`prelaidRows` and `statementsReadingPrelaidRows` run only
			// with the mock overrides parameter, RowPrelay.swift), a row is made only of a declaration the mock worlds
			// share, and `MockWorldsTable` shares no declaration on a cycle or beneath one, nor one receiving only if
			// available a label a mock root may pin. Every mock tree also refuses a read of `nil` only below a declaration
			// of its label of another type (`receiveIsHidden` with `rootBindsEveryReceive`, in the hidden-receive validation
			// of `validatePropertiesAreFulfillable`).
			return (skeleton.reads, Set(skeleton.reads))
		}
		var seen = Set<String>()
		var list = [String]()
		var labelsReadAsValues = Set<String>()
		var variantCallSiteReads = [(label: String, readsValue: Bool)]()
		func add(_ label: String, readByAliasAt aliasIndex: Int? = nil, readsValue: Bool) {
			guard !bodyAnswers(label, inBody: body, readByAliasAt: aliasIndex) else { return }
			if seen.insert(label).inserted {
				list.append(label)
			}
			if readsValue {
				labelsReadAsValues.insert(label)
			}
		}
		func addRead(_ read: PlaceRead) {
			add(read.label, readsValue: read.source != .nil)
		}
		func addReads(of view: Int) {
			for label in reads[view] {
				add(label, readsValue: valueReads[view].contains(label))
			}
		}
		for argument in bodies[body].record?.constructionReads ?? [] {
			addRead(argument)
		}
		for (index, statement) in bodies[body].statements.enumerated() {
			switch statement {
			case let .built(child):
				// A place that declares only its function makes no call of it: what its function takes as cycle parameters, the
				// functions that call it pass.
				for label in reads[child] where bodies[child].record?.declaresOnlyItsFunction != true || !bodies[child].cycleParameterLabels.contains(label) {
					add(label, readsValue: valueReads[child].contains(label))
				}
				callSiteReads(ofCallOf: child, at: index, inBody: body).forEach(addRead)
			case let .inline(record):
				record.constructionReads.forEach(addRead)
			case let .closer(record, target):
				if record.targetVariant == nil {
					record.callSiteReads.forEach(addRead)
					addReads(of: target)
				} else {
					// A call of a variant of the per-type plan stands where today's tree builds the child or closes the cycle;
					// it reads what the variant's body reads, in the body's order, as a built child does. A call of the body's
					// own variant reads nothing new, and what the calls pass comes after every read of the body, so that a
					// function takes its parameters in the order today's walk of its body first meets them
					// (`inOrderTheBodyFirstReceives`) rather than in the order a call's arguments settled on a pass before.
					if target != body {
						addReads(of: target)
					}
					// A cycle argument is read only where the variant called reads its parameter: the reads start empty and
					// settle on the least set, so a label the members of a loop only hand one another, which no statement of
					// theirs reads, is no parameter of theirs (a seam's run struct bound between the loop's places).
					variantCallSiteReads += record.cycleArguments.filter { reads[target].contains($0.argumentLabel) }.map { (label: $0.label, readsValue: $0.source != .nil) }
					variantCallSiteReads += record.passedArguments.flatMap(\.value.reads).map { (label: $0.label, readsValue: $0.source != .nil) }
					variantCallSiteReads += record.reentryUse?.reads.map { (label: $0.label, readsValue: true) } ?? []
				}
			case let .alias(record):
				if let fulfillingProperty = record.fulfillingProperty {
					// A rename's fulfilling property carries no source: it counts as a value, which keeps the line's pass of the
					// label to a closer's target.
					add(fulfillingProperty.label, readByAliasAt: index, readsValue: true)
				}
				record.listedReads.forEach { add($0.label, readByAliasAt: index, readsValue: $0.source != .nil) }
			case let .function(record, function):
				addReads(of: function)
				record.listedReads.forEach(addRead)
			}
		}
		variantCallSiteReads.forEach { add($0.label, readsValue: $0.readsValue) }
		let forwardedLabels = bodies[body].forwardedLabels
		return (list.filter { !forwardedLabels.contains($0) }, labelsReadAsValues.subtracting(forwardedLabels))
	}

	/// Where the reads `readsOfBody` lists escape `body`: a label a rename reads before a binding of it keeps the value
	/// of its first read from outside.
	func escapingReadsOfBody(_ body: Int) -> [String: PathValue] {
		// A leaf's reads escape it nowhere: the module's pass of rows resolved each to a parameter of the row's function, a
		// capture of the root's, or nothing, which the row's text key holds (`RowTextKey.parameters`), and its rows' reads
		// are its own.
		guard !leafBodies.contains(body) else { return [:] }
		let statements = bodies[body].statements
		var escaping = [String: PathValue]()
		func note(_ label: String, readByAliasAt aliasIndex: Int? = nil, _ value: @autoclosure () -> PathValue) {
			guard !bodyAnswers(label, inBody: body, readByAliasAt: aliasIndex) else { return }
			let value = value()
			switch value {
			case .none:
				if escaping[label] == nil {
					escaping[label] = PathValue.none
				}
			case let .statement(declaringBody, _),
			     let .forwarded(declaringBody, _),
			     let .cycleParameter(declaringBody, _):
				if declaringBody != body, escaping[label] == nil || escaping[label] == PathValue.none {
					escaping[label] = value
				}
			}
		}
		for argument in bodies[body].record?.constructionReads ?? [] {
			note(argument.label, pathValue(of: argument, inBody: body, before: statements.count))
		}
		for (index, statement) in statements.enumerated() {
			switch statement {
			case let .built(child):
				// A label the call passes `nil` is answered at the call, and escapes no further.
				let passedNil = labelsPassedNilByCall[[body, index]] ?? []
				for (label, value) in escapingReads[child].sorted(by: { $0.key < $1.key }) where !passedNil.contains(label) {
					note(label, value)
				}
				for argument in callSiteReads(ofCallOf: child, at: index, inBody: body) {
					note(argument.label, pathValue(of: argument, inBody: body, before: index))
				}
			case let .inline(record):
				for argument in record.constructionReads {
					note(argument.label, pathValue(of: argument, inBody: body, before: index))
				}
			case let .closer(record, _):
				// A re-entry the call hands `nil` where it is unneeded is one the body may take all the same.
				for argument in record.callSiteReads where argument.source != .nil || record.reentryUse?.labelsUnneeded.contains(argument.label) != true {
					note(argument.label, pathValue(of: argument, inBody: body, before: index))
				}
			case let .alias(record):
				if let fulfillingProperty = record.fulfillingProperty {
					note(fulfillingProperty.label, readByAliasAt: index, lookUp(fulfillingProperty.label, inBody: body, before: index))
				}
				for read in record.listedReads {
					note(read.label, readByAliasAt: index, pathValue(of: read, inBody: body, before: index))
				}
			case let .function(record, function):
				for (label, value) in escapingReads[function].sorted(by: { $0.key < $1.key }) {
					note(label, value)
				}
				for read in record.listedReads {
					note(read.label, pathValue(of: read, inBody: body, before: index))
				}
			}
		}
		// A closer passes the function it calls each label that function reads and takes as no cycle parameter, which the
		// path key's function captures from above the loop: where the body's own reads of the label read `nil`, as a receive
		// only if available of another type does, the label escapes with the declaration the closer passes, so the body's
		// function takes it from its calls. This pass runs only for such a label: one the body's own reads leave `.none`. A
		// label the function reads only as `nil` (`valueReads`), as where its one read is that same receive, is passed
		// nothing: the declaration above may be of a type that answers none of its reads, and a variant handed it would
		// read a label it takes no parameter of. A target that is no variant is still passed the declaration its own outer
		// view sees, as the path key's function captures it. `labelsPassedNilByCall` cannot answer this: it reads
		// `escapingReads` of the called view, which for a closer's target is not yet computed when this body's are.
		// A target laid out from the module's pass of rows counts every read as a value (`readsOfBody`), a deliberate gap
		// stated there: no closer targets such a row, since `MockWorldsTable` shares nothing on a cycle or beneath one
		// and rows serve mock worlds only, whose trees refuse a read of `nil` only below a declaration of its label.
		for case let (index, .closer(_, target)) in statements.enumerated() {
			for label in reads[target] where escaping[label] == PathValue.none && !bodies[target].cycleParameterLabels.contains(label) {
				// ZZ: a re-entry is handed on only by name: a function that takes none of a label holds none, whatever is declared
				// above the place its first call stands at.
				guard ZZSeams.isOff || !label.contains("_reenter") else { continue }
				// A declaration of the body's own escapes it nowhere: a closer that builds its own body again (a type's
				// instantiator of itself) passes the body's own declaration, which the body's reads, made while it is being
				// built, never read.
				let value = lookUp(label, inBody: body, before: index)
				let isPassed = valueReads[target].contains(label) || !variantBodies.contains(target) && bodies[target].outerView[label] == value
				let isDeclaredByBody = if case let .statement(declaringBody, _) = value {
					declaringBody == body
				} else {
					false
				}
				if isPassed, value != PathValue.none, !isDeclaredByBody {
					escaping[label] = value
				}
			}
		}
		let forwardedLabels = bodies[body].forwardedLabels
		let cycleParameterLabels = bodies[body].cycleParameterLabels
		return escaping.filter { !forwardedLabels.contains($0.key) && !cycleParameterLabels.contains($0.key) }
	}
}
