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

/// TRIAL, never to be merged: which reads of a module's production trees cannot be answered, taken from what the bodies'
/// lookups found (`TypeBodies`), once for the module.
///
/// Every step is over the bodies' reads, calls and rows, and what each call hands: nothing here follows a route.
struct VerdictFromLookups {
	/// A read that fails, or a ring of values.
	struct Finding: Hashable {
		enum Kind: String {
			/// No declaration above provides the value on some chain of calls.
			case unfulfilled
			/// A declaration above provides the value, and a nearer one of the label does not.
			case hidden
			/// As `hidden`, where no declaration above is known to give the value.
			case hiddenUngiven
			/// As `hidden`, for a read only if available whose nearest declaration is the one being built round it.
			case hiddenWhileBuilt
			/// As `hiddenWhileBuilt`, where the value the read asks for is itself still being built further out: it is `nil`.
			case otherFormOfValueBuiltInLoop
			/// In a mock, a required read beneath, or later in, a type that requires the label in a form no one declaration
			/// gives together with it.
			case otherForm
			/// In a mock, what the mocked type declares itself hides from what it builds, though the mock binds the value beside.
			case hiddenAtRoot
			/// In a mock, a forwarded value handed to a read beneath a type that requires the label in another form.
			case forwardedPastOtherForm
			/// The nearest declaration is still being built.
			case beingBuilt
			/// Types that build one another as values alone.
			case ring
		}

		let kind: Kind
		/// The body that reads, or the first of the ring.
		let body: Int
		/// The read, or the call that leads round the ring.
		let read: Int
		/// The body that binds what hides the value or is still being built, where one does.
		var declaringBody = -1
		/// Its item, or its forwarded property where `isForwarded`.
		var declaration = -1
		var isForwarded = false
		/// The call of `declaringBody` through which the read is reached, or -1 where the body itself reads.
		var call = -1
	}

	init(of module: TypeBodies, stateWork: UnsafeMutablePointer<Int>? = nil) {
		self.module = module
		firstRows = module.bodies.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.rows.count) }
		let count = firstRows.last ?? 0
		isGiven = [Bool](repeating: false, count: count)
		isUngiven = isGiven
		isGivenInexactly = isGiven
		isValueBuiltRound = isGiven
		isReadAsItself = isGiven
		receivesItself = isGiven
		receivesItselfRequired = isGiven
		bodyOfRow = [Int](repeating: 0, count: count)
		judge()
		stateWork?.pointee = work
		GenerationWork.record(work, by: .judgingReadsOfTypeBodies)
	}

	private let module: TypeBodies
	private let firstRows: [Int]
	private var bodyOfRow: [Int]
	/// Whether some chain of calls gives each row a value.
	private var isGiven: [Bool]
	/// Whether some chain of calls gives it none, and no required receive between reports that.
	private var isUngiven: [Bool]
	/// Whether some chain gives a value of the non-optional type alone where the row reads the optional one.
	private var isGivenInexactly: [Bool]
	/// Whether some chain hands the row on from beneath the very declaration that gives it, which is still being built.
	private var isValueBuiltRound: [Bool]
	/// Whether a read that is no rename under its own label is among those beneath the row.
	private var isReadAsItself: [Bool]
	private var receivesItself: [Bool]
	private var receivesItselfRequired: [Bool]
	private(set) var findings = [Finding]()
	/// Rows a type's own required receive of another form pins, and the body and read of a reader beneath each.
	/// By the row of a type's own required read of a label: a read only if available beneath the type, in another form.
	private var besideOwnRead = [Int: (body: Int, read: Int)]()
	private var pinned = [Int: (body: Int, read: Int)]()
	private(set) var work = 0

	/// Whether `read` of `body` is a rename that keeps its label: it reads the label it declares.
	private func isRenameUnderOwnLabel(_ read: TypeBody.Read, of body: TypeBody) -> Bool {
		Int(read.spot) < body.items.count && body.items[Int(read.spot)].property.label == module.values[Int(read.value)].property.label
	}

	/// Follows rows down the calls that hand them on, from those of `pending`, marking each in `marks`.
	private mutating func spread(_ pending: [Int], over marks: WritableKeyPath<Self, [Bool]>, stopsAt stops: KeyPath<Self, [Bool]>?) {
		var pending = pending
		while let row = pending.popLast() {
			guard !self[keyPath: marks][row] else { continue }
			self[keyPath: marks][row] = true
			if let stops, self[keyPath: stops][row] {
				continue
			}
			let index = bodyOfRow[row]
			for use in module.bodies[index].uses(ofRow: row - firstRows[index]) {
				work += 1
				pending.append(firstRows[Int(module.bodies[index].calls[Int(use.call)].body)] + Int(use.row))
			}
		}
	}

	private mutating func judge() {
		var inexact = [(row: Int, declaring: Int, value: Int32)]()
		var builtRound = [Int](), given = [Int](), ungiven = [Int](), readAsItself = [Int]()
		for (index, body) in module.bodies.enumerated() {
			for row in body.rows.indices {
				bodyOfRow[firstRows[index] + row] = index
				if body.isRoot {
					ungiven.append(firstRows[index] + row)
				}
			}
			for read in body.reads {
				work += 1
				guard case let .row(row) = read.answer else { continue }
				if Int(read.spot) >= body.items.count {
					receivesItself[firstRows[index] + Int(row)] = true
					if read.isRequired {
						receivesItselfRequired[firstRows[index] + Int(row)] = true
					}
				}
				if !isRenameUnderOwnLabel(read, of: body) {
					readAsItself.append(firstRows[index] + Int(row))
				}
			}
			for call in body.calls {
				for (row, answer) in call.answers.enumerated() {
					work += 1
					let handedTo = firstRows[Int(call.body)] + row
					let value = module.values[Int(module.bodies[Int(call.body)].rows[row].value)]
					let declared: Property
					switch answer {
					case let .item(item), let .made(item):
						declared = body.items[Int(item)].property
					case let .forwarded(position):
						declared = body.forwarded[Int(position)]
					case .nothing:
						if TypeBodies.form(of: value, givenBy: declaredProperty(ofItem: Int(call.spot), in: body)) != nil, body.items[Int(call.spot)].property.label == value.property.label {
							builtRound.append(handedTo)
						}
						continue
					case .row, .notBoundYet, .field, .handed:
						continue
					}
					given.append(handedTo)
					// A required receive of an optional type takes a declaration of the non-optional one only where a
					// declaration of the optional one stands anywhere above, as today.
					if value.acceptsOptional, module.bodies[Int(call.body)].rows[row].isRequired, !declared.typeDescription.isOptional {
						inexact.append((handedTo, index, module.bodies[Int(call.body)].rows[row].value))
					}
				}
			}
		}
		spread(given, over: \.isGiven, stopsAt: nil)
		spread(builtRound, over: \.isValueBuiltRound, stopsAt: nil)
		spread(ungiven, over: \.isUngiven, stopsAt: \.receivesItselfRequired)
		var lackingByValue = [Int32: [Bool]]()
		let unbacked = inexact.filter { entry in
			if lackingByValue[entry.value] == nil {
				lackingByValue[entry.value] = bodiesLackingOptional(entry.value)
			}
			return lackingByValue[entry.value]?[entry.declaring] ?? true
		}
		spread(unbacked.map(\.row), over: \.isGivenInexactly, stopsAt: \.receivesItself)
		// Upwards: a row is read as itself where a row beneath it is.
		var callersOfRow = [[Int]](repeating: [], count: bodyOfRow.count)
		for (index, body) in module.bodies.enumerated() {
			for row in body.rows.indices {
				for use in body.uses(ofRow: row) {
					callersOfRow[firstRows[Int(body.calls[Int(use.call)].body)] + Int(use.row)].append(firstRows[index] + row)
				}
			}
		}
		while let row = readAsItself.popLast() {
			guard !isReadAsItself[row] else { continue }
			isReadAsItself[row] = true
			work += callersOfRow[row].count
			readAsItself += callersOfRow[row]
		}

		for (index, body) in module.bodies.enumerated() {
			judgeReads(of: index, body)
			judgeCalls(of: index, body)
			judgeForms(of: index, body)
		}
		judgeRoots(callersOfRow)
		judgeDeclarationsHiding(besideOwnRead, callersOfRow)
		findRings()
	}

	/// What a mock's root binds: a child of the mocked type reads the type's own declaration of a label, a promoted value's
	/// tree none of them.
	private mutating func judgeRoots(_ callersOfRow: [[Int]]) {
		var readerPinned = pinned
		var pending = pinned.keys.sorted()
		while let row = pending.popLast() {
			for caller in callersOfRow[row] where readerPinned[caller] == nil {
				work += 1
				readerPinned[caller] = readerPinned[row]
				pending.append(caller)
			}
		}
		for body in module.bodies where body.isRoot {
			var own = [String: Property]()
			for dependency in body.scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated, .aliased, .forwarded: own[dependency.property.label] = dependency.property
				case .received: continue
				}
			}
			for (position, call) in body.calls.enumerated() {
				let spot = body.items[Int(call.spot)].property
				for (row, answer) in call.answers.enumerated() {
					work += 1
					let bound: Property?, isForwarded: Bool
					switch answer {
					case let .item(item), let .made(item): (bound, isForwarded) = (body.items[Int(item)].property, false)
					case let .forwarded(position): (bound, isForwarded) = (body.forwarded[Int(position)], true)
					case .nothing, .notBoundYet, .row, .field, .handed: (bound, isForwarded) = (nil, false)
					}
					let called = module.bodies[Int(call.body)].rows[row]
					let value = module.values[Int(called.value)].property
					let handedTo = firstRows[Int(call.body)] + row
					if own[spot.label] == spot, let declaration = own[value.label], let bound, bound != declaration {
						for reader in readers(beneathRow: Int32(row), of: Int(call.body), onlyRequired: false, onlyReadsAsItself: false) {
							findings.append(Finding(kind: .hiddenAtRoot, body: reader.body, read: reader.read, call: position))
						}
					}
					let isForwardedValue: Bool = if case .nothing = answer {
						body.forwarded.contains { $0 == value && own[$0.label] == $0 }
					} else {
						isForwarded && bound.map { own[$0.label] == $0 } ?? false
					}
					if isForwardedValue, let reader = readerPinned[handedTo] {
						findings.append(Finding(kind: .forwardedPastOtherForm, body: reader.body, read: reader.read, call: position))
					}
				}
			}
		}
	}

	/// The declaration that answers a type's own read hides the readers beside it, too.
	private mutating func judgeDeclarationsHiding(_ readersByRow: [Int: (body: Int, read: Int)], _ callersOfRow: [[Int]]) {
		guard !readersByRow.isEmpty else { return }
		var readersByRow = readersByRow
		var pending = readersByRow.keys.sorted()
		while let row = pending.popLast() {
			for caller in callersOfRow[row] where readersByRow[caller] == nil {
				work += 1
				readersByRow[caller] = readersByRow[row]
				pending.append(caller)
			}
		}
		for (index, body) in module.bodies.enumerated() {
			for (position, call) in body.calls.enumerated() {
				for (row, answer) in call.answers.enumerated() {
					work += 1
					guard let reader = readersByRow[firstRows[Int(call.body)] + row] else { continue }
					let bound: Property
					switch answer {
					case let .item(item), let .made(item): bound = body.items[Int(item)].property
					case let .forwarded(position): bound = body.forwarded[Int(position)]
					case .nothing, .notBoundYet, .row, .field, .handed: continue
					}
					let isDeclared = body.scope.instantiable.dependencies.contains { dependency in
						if case .received = dependency.source {
							return false
						}
						return dependency.property == bound
					}
					if isDeclared, TypeBodies.form(of: module.values[Int(module.bodies[reader.body].reads[reader.read].value)], givenBy: bound) == nil {
						findings.append(Finding(kind: .hiddenUngiven, body: reader.body, read: reader.read, declaringBody: index, call: position))
					}
				}
			}
		}
	}

	/// The bodies some chain of calls reaches with no declaration of the optional type of `value` above them.
	private mutating func bodiesLackingOptional(_ value: Int32) -> [Bool] {
		let label = module.values[Int(value)].property.label
		let property = module.values[Int(value)].property
		var isLacking = [Bool](repeating: false, count: module.bodies.count)
		var pending = module.roots
		while let index = pending.popLast() {
			guard !isLacking[index] else { continue }
			isLacking[index] = true
			let body = module.bodies[index]
			work += 1 + body.calls.count
			let provides = body.items.contains { $0.property.typeDescription.isOptional && $0.property.asUnwrappedProperty == property }
				|| body.forwarded.contains { $0.typeDescription.isOptional && $0.asUnwrappedProperty == property }
				|| body.ownNames.contains(label) == false && body.reads.contains { read in
					guard Int(read.spot) >= body.items.count, read.value == value, case let .row(row) = read.answer else { return false }
					// One chain without a value is enough: in a loop, a later turn can give what the first one lacks.
					return read.isRequired || !isUngiven[firstRows[index] + Int(row)]
				}
			if !provides {
				pending += body.calls.map { Int($0.body) }
			}
		}
		return isLacking
	}

	private mutating func judgeReads(of index: Int, _ body: TypeBody) {
		for (position, read) in body.reads.enumerated() where read.isRequired {
			work += 1
			switch read.answer {
			case .notBoundYet:
				findings.append(Finding(kind: .beingBuilt, body: index, read: position, declaringBody: index, declaration: declaration(of: module.values[Int(read.value)].property.label, in: body)?.position ?? -1))
			case let .row(row):
				let row = firstRows[index] + Int(row)
				if isUngiven[row] || isGivenInexactly[row] {
					findings.append(Finding(kind: .unfulfilled, body: index, read: position))
				}
			case .item, .made, .forwarded, .nothing, .field, .handed:
				continue
			}
		}
	}

	/// The item's property as its type spells it: a mock may hold as a lazy wrapper what the mocked type declares as the value.
	private func declaredProperty(ofItem position: Int, in body: TypeBody) -> Property {
		let bound = body.items[position].property
		guard body.isRoot, let instance = bound.asLazilyInstantiatedInstanceProperty,
		      body.scope.instantiable.dependencies.contains(where: { $0.property == instance })
		else { return bound }
		return instance
	}

	private mutating func judgeCalls(of index: Int, _ body: TypeBody) {
		var declarationByLabel: [String: (position: Int, isForwarded: Bool)]?
		for (call, called) in body.calls.enumerated() {
			for (row, answer) in called.answers.enumerated() {
				work += 1
				let calledRow = module.bodies[Int(called.body)].rows[row]
				let value = module.values[Int(calledRow.value)]
				let kind: Finding.Kind
				switch answer {
				case .notBoundYet where calledRow.isRequired:
					kind = .beingBuilt
				case let .row(above) where body.ownNames.contains(value.property.label):
					kind = isGiven[firstRows[index] + Int(above)] ? .hidden : .hiddenUngiven
				case .nothing:
					// Without a value above, or bound only later: only a declaration that doesn't give the value hides it.
					kind = .hiddenUngiven
				case .notBoundYet, .row, .item, .made, .forwarded, .field, .handed:
					continue
				}
				if declarationByLabel == nil {
					var declarations = [String: (position: Int, isForwarded: Bool)]()
					// What a mock binds beside the mocked type's own declarations hides nothing.
					var own = Set<Property>()
					if body.isRoot {
						for dependency in body.scope.instantiable.dependencies {
							switch dependency.source {
							case .instantiated, .aliased, .forwarded: own.insert(dependency.property)
							case .received: continue
							}
						}
					}
					for (position, item) in body.items.enumerated() where !body.isRoot || own.contains(item.property) || item.property.asLazilyInstantiatedInstanceProperty.map(own.contains) ?? false {
						declarations[item.property.label] = (position, false)
					}
					for (position, forwarded) in body.forwarded.enumerated() where !body.isRoot || own.contains(forwarded) {
						declarations[forwarded.label] = (position, true)
					}
					work += declarations.count
					declarationByLabel = declarations
				}
				guard let declaration = declarationByLabel?[value.property.label] ?? (kind == .beingBuilt ? declaration(of: value.property.label, in: body) : nil) else { continue }
				if case .nothing = answer {
					let declared = declaration.isForwarded ? body.forwarded[declaration.position] : declaredProperty(ofItem: declaration.position, in: body)
					if TypeBodies.form(of: value, givenBy: declared) != nil {
						continue
					}
				}
				var onlyReadsAsItself = false
				if kind != .beingBuilt, !declaration.isForwarded, case let .alias(of: renamed, _, _, _) = body.items[declaration.position].kind,
				   renamed.asUnwrappedProperty == value.property
				{
					// Another rename of the same value under its own label reads it past this one.
					onlyReadsAsItself = true
					guard isReadAsItself[firstRows[Int(called.body)] + row] else { continue }
				}
				let isValueOnlyBuiltRound: Bool = if case let .row(above) = answer, !declaration.isForwarded,
				                                     !ScopeGenerator.isBuilder(body.items[declaration.position].property),
				                                     body.items[declaration.position].property.typeDescription.asInstantiatedType == value.property.typeDescription.asInstantiatedType
				{
					isValueBuiltRound[firstRows[index] + Int(above)] && !isGiven[firstRows[index] + Int(above)]
				} else {
					false
				}
				for reader in readers(beneathRow: Int32(row), of: Int(called.body), onlyRequired: kind == .beingBuilt, onlyReadsAsItself: onlyReadsAsItself) {
					let isBuiltRound = kind != .beingBuilt && !declaration.isForwarded && declaration.position == Int(called.spot) && !module.bodies[reader.body].reads[reader.read].isRequired
					findings.append(Finding(kind: isBuiltRound ? (isValueOnlyBuiltRound ? .otherFormOfValueBuiltInLoop : .hiddenWhileBuilt) : kind, body: reader.body, read: reader.read, declaringBody: index, declaration: declaration.position, isForwarded: declaration.isForwarded, call: call))
				}
			}
		}
	}

	/// A type that requires a label from above in one form, and a required read of it in another form, later on the type or
	/// beneath what the type itself builds: no one declaration above answers both. Asked per body, once per call's row.
	private mutating func judgeForms(of index: Int, _ body: TypeBody) {
		let dependencies = body.scope.instantiable.dependencies
		var declared = Set<Property>(), declaredLabels = Set<String>()
		for dependency in dependencies {
			switch dependency.source {
			case .instantiated, .aliased, .forwarded:
				declared.insert(dependency.property)
				declaredLabels.insert(dependency.property.label)
			case .received:
				continue
			}
		}
		func isTypesOwn(_ item: Int32) -> Bool {
			Int(item) < body.items.count && declared.contains(body.items[Int(item)].property)
		}
		var ownByLabel = [String: [Property]]()
		func otherForm(_ property: Property) -> Bool {
			ownByLabel[property.label]?.contains { !DependencyTreeGenerator.oneDeclarationFulfills([property], and: [$0]) } ?? false
		}
		for (position, read) in body.reads.enumerated() where read.isRequired {
			work += 1
			let property = module.values[Int(read.value)].property
			let isAlias = isTypesOwn(read.spot)
			guard isAlias || Int(read.spot) >= body.items.count else { continue }
			switch read.answer {
			case .forwarded:
				if declaredLabels.contains(property.label) {
					continue
				}
			case let .item(item), let .made(item):
				if isTypesOwn(item) {
					continue
				}
			case .row, .nothing, .notBoundYet, .field, .handed:
				break
			}
			if otherForm(property) {
				findings.append(Finding(kind: .otherForm, body: index, read: position))
			}
			ownByLabel[property.label, default: []].append(property)
		}
		// A mock's root binds what the mocked type receives and has no reads of its own.
		if body.isRoot {
			for dependency in dependencies {
				work += 1
				if case let .received(onlyIfAvailable) = dependency.source, !onlyIfAvailable {
					ownByLabel[dependency.property.label, default: []].append(dependency.property.asUnwrappedProperty)
				}
			}
		}
		guard !ownByLabel.isEmpty else { return }
		for call in body.calls where isTypesOwn(call.spot) {
			let called = module.bodies[Int(call.body)]
			for (position, row) in called.rows.enumerated() where !row.isRequired {
				work += 1
				let property = module.values[Int(row.value)].property
				guard !declaredLabels.contains(property.label), otherForm(property) else { continue }
				let above: Int32? = switch call.answers[position] {
				case let .row(above): above
				case .nothing: body.rows.firstIndex { $0.value == row.value }.map(Int32.init)
				case .notBoundYet, .item, .made, .forwarded, .field, .handed: nil
				}
				if case .nothing = call.answers[position] {
					// The type's own read keeps the other form from its callers: the reader goes with that read's row.
					for read in body.reads where read.isRequired && module.values[Int(read.value)].property.label == property.label {
						if case let .row(own) = read.answer,
						   let reader = readers(beneathRow: Int32(position), of: Int(call.body), onlyRequired: false, onlyReadsAsItself: false).first
						{
							besideOwnRead[firstRows[index] + Int(own)] = reader
						}
					}
				}
				if let above,
				   let reader = readers(beneathRow: Int32(position), of: Int(call.body), onlyRequired: false, onlyReadsAsItself: false).first
				{
					pinned[firstRows[index] + Int(above)] = reader
				}
			}
			for (position, row) in called.rows.enumerated() where row.isRequired {
				work += 1
				let property = module.values[Int(row.value)].property
				guard !declaredLabels.contains(property.label), otherForm(property),
				      let reader = readers(beneathRow: Int32(position), of: Int(call.body), onlyRequired: true, onlyReadsAsItself: false).first
				else { continue }
				findings.append(Finding(kind: .otherForm, body: reader.body, read: reader.read))
			}
		}
	}

	private func declaration(of label: String, in body: TypeBody) -> (position: Int, isForwarded: Bool)? {
		body.items.firstIndex { $0.property.label == label }.map { ($0, false) } ?? body.forwarded.firstIndex { $0.label == label }.map { ($0, true) }
	}

	/// Only after a failure: the reads beneath a row that is hidden, or the first required one of a value still being built.
	private mutating func readers(beneathRow row: Int32, of body: Int, onlyRequired: Bool, onlyReadsAsItself: Bool) -> [(body: Int, read: Int)] {
		var found = [(body: Int, read: Int)]()
		var visited = Set<Int>()
		var pending = [(body: body, row: row)]
		while let next = pending.popLast() {
			guard visited.insert(firstRows[next.body] + Int(next.row)).inserted else { continue }
			let body = module.bodies[next.body]
			for read in body.reads(ofRow: Int(next.row)) {
				if onlyRequired, !body.reads[Int(read)].isRequired {
					continue
				}
				if onlyReadsAsItself, isRenameUnderOwnLabel(body.reads[Int(read)], of: body) {
					continue
				}
				found.append((next.body, Int(read)))
				if onlyRequired {
					return found
				}
			}
			for use in body.uses(ofRow: Int(next.row)).reversed() {
				pending.append((Int(body.calls[Int(use.call)].body), use.row))
			}
		}
		return found
	}

	/// Types that build one another through constants and lazy values alone.
	private mutating func findRings() {
		let valueCalls = module.bodies.map { body in
			body.calls.indices.filter { !ScopeGenerator.isBuilder(body.items[Int(body.calls[$0].spot)].property) }
		}
		let components = ScopeGenerator.stronglyConnectedComponents(of: module.bodies.indices.map { index in Set(valueCalls[index].map { Int(module.bodies[index].calls[$0].body) }) })
		var reported = Set<Int>()
		for index in module.bodies.indices {
			for call in valueCalls[index] {
				work += 1
				if components[Int(module.bodies[index].calls[call].body)] == components[index], reported.insert(components[index]).inserted {
					findings.append(Finding(kind: .ring, body: index, read: call))
				}
			}
		}
	}
}

extension VerdictFromLookups {
	/// One line per finding: its kind, the reading type and label, where it is declared, and the declaration in its way.
	func described() -> [String] {
		findings.map { finding in
			let body = module.bodies[finding.body]
			let dependencies = body.scope.instantiable.dependencies
			let dependency = finding.kind == .ring ? dependencies[Int(body.items[Int(body.calls[finding.read].spot)].dependency)] : dependencies[Int(body.reads[finding.read].dependency)]
			var line = "\(finding.kind.rawValue) \(body.scope.instantiable.concreteInstantiable.asSource).\(dependency.property.label) @\(dependency.declarationLocation.map(\.short) ?? "-")"
			if finding.declaringBody >= 0, finding.declaration >= 0 {
				let declaring = module.bodies[finding.declaringBody]
				let property = finding.isForwarded ? declaring.forwarded[finding.declaration] : declaring.items[finding.declaration].property
				line += " by \(declaring.scope.instantiable.concreteInstantiable.asSource).\(property.asSource)"
			}
			return line
		}
	}
}

extension VerdictFromLookups {
	/// Only after a failure: for each finding where its error would point, and the first chain of types that shows it, in
	/// declaration order. Each state of the search (a body, one of its rows, and what the chain has met) is entered once.
	func texts() -> [String] {
		// A type's plain and `@Sendable` bodies fail alike: one error per place, with the shorter chain.
		var positions = [String: Int]()
		return findings.map { finding -> String in
			let body = module.bodies[finding.body]
			let reading = body.scope.instantiable
			switch finding.kind {
			case .ring:
				return ringText(enteredThrough: finding.body)
			case .beingBuilt:
				let dependency = reading.dependencies[Int(body.reads[finding.read].dependency)]
				return "\(dependency.declarationLocation.map(\.short) ?? "-") cycle received"
			case .unfulfilled, .hidden, .hiddenUngiven, .hiddenWhileBuilt, .otherFormOfValueBuiltInLoop, .otherForm, .hiddenAtRoot, .forwardedPastOtherForm:
				let dependency = reading.dependencies[Int(body.reads[finding.read].dependency)]
				let chain = firstChain(showing: finding)?.map(\.asSource).joined(separator: " -> ") ?? "NO CHAIN"
				return "\(dependency.declarationLocation.map(\.short) ?? "-") \(finding.kind.rawValue) \(chain)"
			}
		}.reduce(into: [String]()) { texts, text in
			let parts = text.split(separator: " ", maxSplits: 2)
			let isRing = parts[1] == "cycle" && parts[2] != "received"
			let key = isRing ? Set(String(parts[2]).components(separatedBy: " -> ")).sorted().joined() : "\(parts[0]) \(parts[1])"
			if let position = positions[key] {
				if !isRing, text.components(separatedBy: " -> ").count < texts[position].components(separatedBy: " -> ").count {
					texts[position] = text
				}
			} else {
				positions[key] = texts.count
				texts.append(text)
			}
		}
	}

	private struct ChainState: Hashable {
		let body: Int
		let row: Int32
		/// 0 where nothing above gives the value, 1 where it is given, 2 beneath the declaration that hides it.
		let phase: Int
	}

	private func callsInDeclarationOrder(of body: TypeBody) -> [Int] {
		// Trial: the order of labels instead gives a chain that doesn’t follow the order of the properties.
		if VerdictTrial.namesChainsInLabelOrder {
			body.calls.indices.sorted { (body.items[Int(body.calls[$0].spot)].property.label, $0) < (body.items[Int(body.calls[$1].spot)].property.label, $1) }
		} else {
			declarationOrder(of: body)
		}
	}

	private func declarationOrder(of body: TypeBody) -> [Int] {
		body.calls.indices.sorted { (body.items[Int(body.calls[$0].spot)].dependency, $0) < (body.items[Int(body.calls[$1].spot)].dependency, $1) }
	}

	private func firstChain(showing finding: Finding) -> [TypeDescription]? {
		let read = module.bodies[finding.body].reads[finding.read]
		let isInexact: Bool = if finding.kind == .unfulfilled, case let .row(row) = read.answer {
			!isUngiven[firstRows[finding.body] + Int(row)]
		} else {
			false
		}
		let wanted = module.values[Int(read.value)].property
		var visited = Set<ChainState>()
		var entered = [(state: ChainState, parent: Int, type: TypeDescription)]()
		var pending = [(state: ChainState, parent: Int, type: TypeDescription)]()
		for root in module.roots.reversed() {
			pending.append((ChainState(body: root, row: -1, phase: 0), -1, module.bodies[root].scope.instantiable.concreteInstantiable))
		}
		while let next = pending.popLast() {
			guard visited.insert(next.state).inserted else { continue }
			entered.append(next)
			let position = entered.count - 1
			let index = next.state.body
			let body = module.bodies[index]
			let target = finding.kind == .hidden ? 2 : isInexact ? 1 : 0
			if index == finding.body, next.state.phase == target, target == 0 || read.answer == .row(next.state.row) {
				var types = [module.bodies[index].scope.instantiable.concreteInstantiable]
				var parent = next.parent
				while parent >= 0 {
					types.append(entered[parent].type)
					parent = entered[parent].parent
				}
				return types.reversed()
			}
			for call in callsInDeclarationOrder(of: body).reversed() {
				let called = body.calls[call]
				let type = body.items[Int(called.spot)].property.asValidatedForDependencyCycles.typeDescription
				var isGivenHere = false
				for (row, answer) in called.answers.enumerated() where module.values[Int(module.bodies[Int(called.body)].rows[row].value)].property == wanted {
					switch answer {
					case .item, .made, .forwarded:
						isGivenHere = true
						if target > 0 {
							pending.append((ChainState(body: Int(called.body), row: Int32(row), phase: 1), position, type))
						}
					case let .row(above):
						if next.state.phase > 0, above == next.state.row {
							let isHere = index == finding.declaringBody && call == finding.call
							pending.append((ChainState(body: Int(called.body), row: Int32(row), phase: isHere ? 2 : next.state.phase), position, type))
						}
					case .nothing, .notBoundYet, .field, .handed:
						continue
					}
				}
				if next.state.phase == 0, !isGivenHere || target > 0 {
					pending.append((ChainState(body: Int(called.body), row: -1, phase: 0), position, type))
				}
			}
		}
		return nil
	}

	/// The first ring met from the first body of the ring's component a chain in declaration order enters.
	private func ringText(enteredThrough member: Int) -> String {
		let valueCalls = module.bodies.map { body in
			callsInDeclarationOrder(of: body).filter { !ScopeGenerator.isBuilder(body.items[Int(body.calls[$0].spot)].property) }
		}
		let components = ScopeGenerator.stronglyConnectedComponents(of: module.bodies.indices.map { index in Set(valueCalls[index].map { Int(module.bodies[index].calls[$0].body) }) })
		var visited = Set<Int>()
		var pending = Array(module.roots.reversed())
		var start = member
		while let index = pending.popLast() {
			guard visited.insert(index).inserted else { continue }
			if components[index] == components[member] {
				start = index
				break
			}
			let body = module.bodies[index]
			pending += callsInDeclarationOrder(of: body).reversed().map { Int(body.calls[$0].body) }
		}
		var path = [(body: Int, next: Int)]()
		path.append((start, 0))
		var done = Set<Int>()
		while let last = path.last {
			guard last.next < valueCalls[last.body].count else {
				done.insert(last.body)
				path.removeLast()
				continue
			}
			path[path.count - 1].next += 1
			let body = module.bodies[last.body]
			let call = body.calls[valueCalls[last.body][last.next]]
			let called = Int(call.body)
			guard components[called] == components[member], !done.contains(called) else { continue }
			if let first = path.firstIndex(where: { $0.body == called }) {
				let closing = body.scope.instantiable.dependencies[Int(body.items[Int(call.spot)].dependency)]
				let members = [body.items[Int(call.spot)].property.asValidatedForDependencyCycles.typeDescription.asSource] + path[first...].dropLast().map { entry in
					let member = module.bodies[entry.body]
					return member.items[Int(member.calls[valueCalls[entry.body][entry.next - 1]].spot)].property.asValidatedForDependencyCycles.typeDescription.asSource
				}
				return "\(closing.declarationLocation.map(\.short) ?? "-") cycle " + (members + [members[0]]).joined(separator: " -> ")
			}
			path.append((called, 0))
		}
		return "- cycle NO RING"
	}
}
