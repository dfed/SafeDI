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
	/// Whether a read that is no rename under its own label is among those beneath the row.
	private var isReadAsItself: [Bool]
	private var receivesItself: [Bool]
	private var receivesItselfRequired: [Bool]
	private(set) var findings = [Finding]()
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
		var given = [Int](), ungiven = [Int](), readAsItself = [Int]()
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
					case .nothing, .row:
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
		}
		findRings()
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
			case .nothing:
				findings.append(Finding(kind: .beingBuilt, body: index, read: position, declaringBody: index, declaration: declaration(of: module.values[Int(read.value)].property.label, in: body)?.position ?? -1))
			case let .row(row):
				let row = firstRows[index] + Int(row)
				if isUngiven[row] || isGivenInexactly[row] {
					findings.append(Finding(kind: .unfulfilled, body: index, read: position))
				}
			case .item, .made, .forwarded:
				continue
			}
		}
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
				case .nothing where calledRow.isRequired:
					kind = .beingBuilt
				case let .row(above) where body.ownNames.contains(value.property.label) && isGiven[firstRows[index] + Int(above)]:
					kind = .hidden
				case .nothing, .row, .item, .made, .forwarded:
					continue
				}
				if declarationByLabel == nil {
					var declarations = [String: (position: Int, isForwarded: Bool)]()
					for (position, item) in body.items.enumerated() {
						declarations[item.property.label] = (position, false)
					}
					for (position, forwarded) in body.forwarded.enumerated() {
						declarations[forwarded.label] = (position, true)
					}
					work += declarations.count
					declarationByLabel = declarations
				}
				guard let declaration = declarationByLabel?[value.property.label] else { continue }
				var onlyReadsAsItself = false
				if kind == .hidden, !declaration.isForwarded, case let .alias(of: renamed, _, _, _) = body.items[declaration.position].kind,
				   renamed.asUnwrappedProperty == value.property
				{
					// Another rename of the same value under its own label reads it past this one.
					onlyReadsAsItself = true
					guard isReadAsItself[firstRows[Int(called.body)] + row] else { continue }
				}
				for reader in readers(beneathRow: Int32(row), of: Int(called.body), onlyRequired: kind == .beingBuilt, onlyReadsAsItself: onlyReadsAsItself) {
					findings.append(Finding(kind: kind, body: reader.body, read: reader.read, declaringBody: index, declaration: declaration.position, isForwarded: declaration.isForwarded, call: call))
				}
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
			case .unfulfilled, .hidden:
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
					case .nothing:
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
