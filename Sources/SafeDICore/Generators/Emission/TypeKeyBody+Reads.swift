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
	// MARK: Reads

	/// The labels each place's function reads and does not bind, and where its reads escape it; `false` where they do not
	/// settle.
	mutating func computeReads() -> Bool {
		// Each pass recomputes, in reverse order, only a body one of whose children or closed-on targets changed since the
		// body was last computed: recomputing any other gives what it holds, so every pass ends as a pass over every body
		// would, at a cost that follows what changes.
		let dependents = dependentsOfBodies()
		postOrder = postOrderOfViews()
		reads = Array(repeating: [], count: bodies.count)
		guard settle(dependents: dependents, recompute: { layout, body in
			let bodyReads = layout.readsOfBody(body)
			guard bodyReads != layout.reads[body] else { return false }
			layout.reads[body] = bodyReads
			return true
		}) else { return false }
		escapingReads = Array(repeating: [:], count: bodies.count)
		for body in postOrder {
			escapingReads[body] = escapingReadsOfBody(body)
		}
		requiredReads = Array(repeating: [], count: bodies.count)
		guard settle(dependents: dependents, recompute: { layout, body in
			let required = layout.requiredReadsOfBody(body)
			guard required != layout.requiredReads[body] else { return false }
			layout.requiredReads[body] = required
			return true
		}) else { return false }
		readTypes = Array(repeating: [:], count: bodies.count)
		// Only a label declared with two types or forms has a declaration of another than a read of it reads, so a root
		// without one, as nearly every root is, reads no types.
		let labelsDeclaredWithSeveralTypes = labelsDeclaredWithSeveralTypes()
		if !labelsDeclaredWithSeveralTypes.isEmpty {
			guard settle(dependents: dependents, recompute: { layout, body in
				let types = layout.readTypesOfBody(body, among: labelsDeclaredWithSeveralTypes)
				guard types != layout.readTypes[body] else { return false }
				layout.readTypes[body] = types
				return true
			}) else { return false }
		}
		valueReads = Array(repeating: [], count: bodies.count)
		lazyWrapperReads = Array(repeating: [], count: bodies.count)
		// Only a rename bound as an optional lazy wrapper is a declaration that serves the reads of its wrapper and not
		// those of its instance, so a root without one, as nearly every root is, reads no forms.
		guard bodies.contains(where: { body in body.statements.contains(where: Self.bindsOptionalLazyWrapperRename) }) else { return true }
		guard settle(dependents: dependents, recompute: { layout, body in
			let forms = layout.readFormsOfBody(body)
			guard forms.value != layout.valueReads[body] || forms.lazyWrapper != layout.lazyWrapperReads[body] else { return false }
			layout.valueReads[body] = forms.value
			layout.lazyWrapperReads[body] = forms.lazyWrapper
			return true
		}) else { return false }
		// A view that reads both the wrapper and its instance where such a rename is the label's nearest declaration is
		// handed the rename for the one read and `nil` for the other, which one parameter does not carry.
		return !bodies.indices.dropFirst().contains { body in
			valueReads[body].intersection(lazyWrapperReads[body]).contains { label in
				bodies[body].edges.contains { edge in
					bindsOptionalLazyWrapperRename(outerDeclarationsByEdge[[edge.parent, edge.position]]?[label] ?? lookUp(label, inBody: edge.parent, before: edge.position), labeled: label)
				}
			}
		}
	}

	/// Whether `statement` binds a rename typed as an optional lazy wrapper.
	static func bindsOptionalLazyWrapperRename(_ statement: Statement) -> Bool {
		guard case let .alias(record) = statement else { return false }
		return record.property.typeDescription.isOptional && record.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil
	}

	/// Whether `value` is a statement that binds `label` as a rename typed as an optional lazy wrapper: a declaration
	/// that offers its wrapper and no instance, as the tree binds a rename with its declared type
	/// (`Dependency.lazilyInstantiatedInstanceProperty`).
	func bindsOptionalLazyWrapperRename(_ value: PathValue, labeled label: String) -> Bool {
		// The root's first statements stand for declarations outside it, such as what a fill's function takes, which offer
		// their instance: no rename binds them.
		guard case let .statement(body, index) = value, body != 0 || index >= outerDeclarationCount, case let .alias(record) = bodies[body].statements[index] else { return false }
		return record.property.label == label && Self.bindsOptionalLazyWrapperRename(bodies[body].statements[index])
	}

	/// Whether `value`, the nearest declaration of `label` where a place of view `body` is built, serves no read of the
	/// label inside the view: a rename bound as an optional lazy wrapper, where every read inside reads the instance. The
	/// tree passes each such read `nil`, so the place resolves the label to no declaration.
	///
	/// So does a declaration of another type or form than every read of the label inside the view, none of which
	/// requires a value: it hides every declaration above it and provides no form a read reads
	/// (`ScopeGenerator.provides(_:aFormReadBy:)`), as a `LazilyInstantiated` does a read of a
	/// `SendableLazilyInstantiated`, whether the view reads the label itself or hands it on to a view it calls.
	func servesNoRead(_ value: PathValue, of label: String, readInBody body: Int) -> Bool {
		if valueReads[body].contains(label), !lazyWrapperReads[body].contains(label), bindsOptionalLazyWrapperRename(value, labeled: label) {
			return true
		} else {
			// A lazy wrapper a body builds provides the forms its type says. Any other is left to the rule above: a seam's
			// memo of an optional value is read through its storage, which no form of a declaration says.
			guard !requiredReads[body].contains(label), let types = readTypes[body][label], let declaredType = type(of: value, label: label),
			      declaredType.unwrapped.lazilyInstantiatedInstanceType == nil || isBuiltStatement(value)
			else { return false }
			let declared = Property(label: label, typeDescription: declaredType)
			return !types.contains { ScopeGenerator.provides(declared, aFormReadBy: Property(label: label, typeDescription: $0)) }
		}
	}

	/// Whether `value` is a statement that builds its property in a function of its own.
	func isBuiltStatement(_ value: PathValue) -> Bool {
		guard case let .statement(body, index) = value, case .built = bodies[body].statements[index] else { return false }
		return true
	}

	/// The labels some two declarations of the root's bodies declare with different types or forms: statements,
	/// forwarded properties and cycle parameters. One pass over the declarations.
	func labelsDeclaredWithSeveralTypes() -> Set<String> {
		var typeByLabel = [String: TypeDescription]()
		var labels = Set<String>()
		func note(_ label: String, _ type: TypeDescription?) {
			// A lazy wrapper and its instance are two forms: a read of one wrapper reads no other wrapper.
			guard let type = type?.unwrapped else { return }
			if let known = typeByLabel[label] {
				if known != type {
					labels.insert(label)
				}
			} else {
				typeByLabel[label] = type
			}
		}
		for body in bodies.indices {
			for (label, positions) in bodies[body].positionsByLabel {
				for position in positions {
					if let skeleton = skeletonsByBody[body], leafBodies.contains(body) {
						// A row read as a leaf holds no statements: its declarations are the pass's records of them.
						let record = skeleton.children[position]
						let bound = record.boundProperty
						if bound.label == label {
							note(label, bound.typeDescription)
						} else if case let .alias(alias) = record {
							note(label, alias.otherBindings.first { $0.label == label }?.typeDescription)
						}
					} else {
						note(label, type(of: .statement(body: body, index: position), label: label))
					}
				}
			}
			for property in bodies[body].record?.parameterProperties ?? [] {
				note(property.label, property.typeDescription)
			}
			for parameter in bodies[body].cycleParameters {
				note(parameter.label, parameter.typeDescription)
			}
		}
		return labels
	}

	/// For each of `labels` that `body` reads, the types its reads inside the body read it as. A read no declaration
	/// answers (`ArgumentSource.nil`) reads none.
	func readTypesOfBody(_ body: Int, among labels: Set<String>) -> [String: Set<TypeDescription>] {
		var types = [String: Set<TypeDescription>]()
		forEachRead(ofBody: body, property: { property in
			if labels.contains(property.label) {
				types[property.label, default: []].insert(property.typeDescription)
			}
		}, child: { child, labelsLeftOut in
			for (label, childTypes) in readTypes[child] where !labelsLeftOut.contains(label) {
				types[label, default: []].formUnion(childTypes)
			}
		})
		let reads = Set(reads[body])
		return types.filter { reads.contains($0.key) }
	}

	/// The labels of `body`'s reads that some read inside it reads as a value, and those some read inside it reads as a
	/// lazy wrapper. A read no declaration answers (`ArgumentSource.nil`) reads neither.
	func readFormsOfBody(_ body: Int) -> (value: Set<String>, lazyWrapper: Set<String>) {
		var value = Set<String>()
		var lazyWrapper = Set<String>()
		forEachRead(ofBody: body, property: { property in
			if property.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil {
				value.insert(property.label)
			} else {
				lazyWrapper.insert(property.label)
			}
		}, child: { child, labelsLeftOut in
			value.formUnion(valueReads[child].subtracting(labelsLeftOut))
			lazyWrapper.formUnion(lazyWrapperReads[child].subtracting(labelsLeftOut))
		})
		return (value.intersection(reads[body]), lazyWrapper.intersection(reads[body]))
	}

	/// Hands `property` each read `body`'s own statements make that some declaration answers, as the label and type it
	/// reads, and `child` each body whose reads `body` reads too, with the labels of its reads to leave out.
	func forEachRead(ofBody body: Int, property noteProperty: (Property) -> Void, child noteChild: (Int, Set<String>) -> Void) {
		func note(_ read: PlaceRead) {
			if read.source != .nil {
				noteProperty(Property(label: read.label, typeDescription: read.property.typeDescription))
			}
		}
		bodies[body].record?.constructionReads.forEach(note)
		for statement in bodies[body].statements {
			switch statement {
			case let .built(child):
				noteChild(child, bodies[child].record?.declaresOnlyItsFunction == true ? bodies[child].cycleParameterLabels : [])
				bodies[child].record?.callSiteReads.forEach(note)
			case let .inline(record):
				record.constructionReads.forEach(note)
			case let .closer(record, target):
				record.callSiteReads.forEach(note)
				noteChild(target, [])
			case let .alias(record):
				if let fulfillingProperty = record.fulfillingProperty {
					noteProperty(fulfillingProperty)
				}
				record.listedReads.forEach(note)
			case let .function(record, function):
				noteChild(function, [])
				record.listedReads.forEach(note)
			}
		}
	}

	/// The bodies whose reads read each body's: the body holding it as a child, and each body holding a closer on it.
	func dependentsOfBodies() -> [[Int]] {
		var dependents = [[Int]](repeating: [], count: bodies.count)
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
		variantBodies.allSatisfy { variant in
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
		var isVisited = [Bool](repeating: false, count: bodies.count)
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
		var placesByBody = [Int](repeating: 0, count: bodies.count)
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
		var dirty = [Bool](repeating: true, count: bodies.count)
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
		for statement in bodies[body].statements {
			switch statement {
			case let .built(child):
				required.formUnion(bodies[child].record?.declaresOnlyItsFunction == true ? requiredReads[child].subtracting(bodies[child].cycleParameterLabels) : requiredReads[child])
				bodies[child].record?.callSiteReads.forEach(note)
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

	/// The labels `body`'s statements read from outside it: each read the body does not answer (`bodyAnswers`). A
	/// label-keeping rename (`let x = x`) reads its label before binding it, so its read stays one from outside.
	func readsOfBody(_ body: Int) -> [String] {
		if let skeleton = skeletonsByBody[body] {
			return skeleton.reads
		}
		var seen = Set<String>()
		var list = [String]()
		var variantCallSiteReads = [String]()
		func add(_ label: String, readByAliasAt aliasIndex: Int? = nil) {
			if !bodyAnswers(label, inBody: body, readByAliasAt: aliasIndex), seen.insert(label).inserted {
				list.append(label)
			}
		}
		for argument in bodies[body].record?.constructionReads ?? [] {
			add(argument.label)
		}
		for (index, statement) in bodies[body].statements.enumerated() {
			switch statement {
			case let .built(child):
				// A place that declares only its function makes no call of it: what its function takes as cycle parameters, the
				// functions that call it pass.
				for label in reads[child] where bodies[child].record?.declaresOnlyItsFunction != true || !bodies[child].cycleParameterLabels.contains(label) {
					add(label)
				}
				for argument in bodies[child].record?.callSiteReads ?? [] {
					add(argument.label)
				}
			case let .inline(record):
				record.constructionReads.forEach { add($0.label) }
			case let .closer(record, target):
				if record.targetVariant == nil {
					record.callSiteReads.forEach { add($0.label) }
					reads[target].forEach { add($0) }
				} else {
					// A call of a variant of the per-type plan stands where today's tree builds the child or closes the cycle;
					// it reads what the variant's body reads, in the body's order, as a built child does. A call of the body's
					// own variant reads nothing new, and what the calls pass comes after every read of the body, so that a
					// function takes its parameters in the order today's walk of its body first meets them
					// (`inOrderTheBodyFirstReceives`) rather than in the order a call's arguments settled on a pass before.
					if target != body {
						reads[target].forEach { add($0) }
					}
					variantCallSiteReads += record.callSiteReads.map(\.label)
				}
			case let .alias(record):
				if let fulfillingProperty = record.fulfillingProperty {
					add(fulfillingProperty.label, readByAliasAt: index)
				}
				record.listedReads.forEach { add($0.label, readByAliasAt: index) }
			case let .function(record, function):
				reads[function].forEach { add($0) }
				record.listedReads.forEach { add($0.label) }
			}
		}
		variantCallSiteReads.forEach { add($0) }
		return list.filter { !bodies[body].forwardedLabels.contains($0) }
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
				for (label, value) in escapingReads[child].sorted(by: { $0.key < $1.key }) {
					note(label, value)
				}
				for argument in bodies[child].record?.callSiteReads ?? [] {
					note(argument.label, pathValue(of: argument, inBody: body, before: index))
				}
			case let .inline(record):
				for argument in record.constructionReads {
					note(argument.label, pathValue(of: argument, inBody: body, before: index))
				}
			case let .closer(record, _):
				for argument in record.callSiteReads {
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
		let forwardedLabels = bodies[body].forwardedLabels
		let cycleParameterLabels = bodies[body].cycleParameterLabels
		return escaping.filter { !forwardedLabels.contains($0.key) && !cycleParameterLabels.contains($0.key) }
	}
}
