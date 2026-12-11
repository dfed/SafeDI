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

/// A class of the module's pass of rows (`TypeKeyBody.prelaidRows(of:outerDeclarations:namesInScope:rootPassedArgumentNames:)`),
/// as a world that reads a row as a leaf names it without reading it: what the world's layout of the class's body would
/// claim and key, said of the pass's classes.
struct PrelaidClass: Sendable {
	/// The row the class's representative builds, `nil` for a class that is no row's.
	let row: Int32?
	/// The rows the class's members build, each once, in the order its members first build them: the representative's
	/// first. A row the module's pass reaches at two places is two members of one class.
	let rows: [Int32]
	/// The name the class's function is claimed under before the allocator names it apart.
	let functionBaseName: String
	/// The names of the parameters the representative's calls hand it, which every layout reserves.
	let reservedParameterNames: [String]
	/// Whether a member's function is `@Sendable` of itself.
	let isSendableOfItself: Bool
	/// What the row's function text depends on beyond its row and its mark (`RowTextKey.parameters`).
	let parameters: [String]
	/// The labels the class's function takes as parameters of what it reads from above, in its reads' order: the pass
	/// decides this over every call of the class, so a label a row's own reads say it captures can be one of them.
	let passedReadLabels: [String]
	/// The labels the class's function captures of what it reads from above where the declaration is one the root's body
	/// (class 0) makes, in its reads' order.
	let rootCapturedReadLabels: [String]
	/// The class each statement of the class's body calls, by statement, `nil` for a statement that calls none.
	let calleeClasses: [Int?]
	/// What the class's structural key starts with: a body a world reads itself that starts alike may share its class.
	let header: StructuralKeyParts.Part?
}

/// A class a world names without reading it, beneath a row it reads as a leaf: which class of the module's pass it is, and
/// what the world names and marks of it.
struct LeafDescendantClass {
	let passClass: Int
	/// Where the class stands among the world's classes in the order the walk would first reach a member.
	let position: Int
	var isDecorated = false
	var functionName = ""
	/// The statement of the world's root body the class's function is declared before.
	var placementIndex = Int.max
}

extension TypeKeyLayout {
	/// Each class of this layout, said as `PrelaidClass`, by class.
	func prelaidClasses() -> [PrelaidClass] {
		membersByClass.indices.map { owner in
			let representative = representative(of: owner)
			let firstMember = owner == 0 ? 0 : membersByClass[owner][0]
			return PrelaidClass(
				row: representative?.row,
				rows: owner == 0 ? [] : rows(ofClass: owner),
				functionBaseName: representative.map { ScopeGenerator.functionName(toBuildPropertyNamed: $0.property.label) } ?? "",
				reservedParameterNames: representative?.passedArguments.map(\.parameterName) ?? [],
				isSendableOfItself: owner != 0 && membersByClass[owner].contains { bodies[$0].record?.isSendable == true },
				parameters: owner == 0 ? [] : parameterSignature(ofClass: owner),
				passedReadLabels: owner == 0 ? [] : reads[membersByClass[owner][0]].filter { outcomes[owner][$0] == .passed },
				rootCapturedReadLabels: owner == 0 ? [] : reads[membersByClass[owner][0]].filter { label in
					switch outcomes[owner][label] {
					case let .captured(.statement(declaringOwner, _))?, let .captured(.forwarded(declaringOwner, _))?, let .captured(.read(declaringOwner, _))?:
						declaringOwner == 0
					case .captured(.none)?, .none?, .passed?, nil:
						false
					}
				},
				calleeClasses: statements(ofClass: owner).map(calleeClass(of:)),
				header: owner == 0 ? nil : structuralHeader(of: firstMember),
			)
		}
	}

	/// The rows `owner`'s members build, each once, in member order.
	private func rows(ofClass owner: Int) -> [Int32] {
		var seen = Set<Int32>()
		return membersByClass[owner].compactMap { member in
			bodies[member].record?.row.flatMap { seen.insert($0).inserted ? $0 : nil }
		}
	}

	/// `body`'s structural header in its family, which two layouts compare as a value: no layout's part ids reach another.
	func structuralHeader(of body: Int) -> StructuralKeyParts.Part? {
		structuralHeaderPart(of: body, isInSendableFamily: bodies[body].isInSendableFamily)
	}

	/// The skeleton of the row `owner`'s members are read as a leaf of, or `nil` for a class whose bodies this layout read.
	func leafSkeleton(ofClass owner: Int) -> RowSkeleton? {
		guard owner != 0, leafBodies.contains(membersByClass[owner][0]) else { return nil }
		return skeletonsByBody[membersByClass[owner][0]]
	}

	/// Each class of the module’s pass beneath the rows this layout reads as leaves, in the order a walk into them would
	/// first reach a member, each placed in the order of the world’s classes right after the leaf that first reaches it.
	/// Returns the rows to walk instead of reading as leaves: where a world’s own class could share a class with one
	/// beneath a leaf, which only a walk into the rows tells apart, the leaf and the rows between it and that class, and
	/// none where every leaf reads.
	mutating func readLeafDescendants() -> Set<Int32> {
		guard !leafBodies.isEmpty, let classes = prelaidRows?.classes else { return [] }
		// A body this layout reads stands for a leaf’s whole class or for none of it, or the world walks every row.
		for owner in membersByClass.indices.dropFirst() where membersByClass[owner].contains(where: leafBodies.contains) {
			guard membersByClass[owner].allSatisfy(leafBodies.contains) else { return Set(leafBodies.compactMap { bodies[$0].record?.row }) }
		}
		var rowsToWalk = Set<Int32>()
		var walkedPassClasses = [Int]()
		var headersOfReadBodies = Set<StructuralKeyParts.Part>()
		// A row the world walks is a body it reads too.
		for owner in membersByClass.indices.dropFirst() where leafSkeleton(ofClass: owner) == nil {
			for member in membersByClass[owner] {
				if let header = structuralHeader(of: member) {
					headersOfReadBodies.insert(header)
				}
			}
		}
		// A row the world reads as a leaf and also meets beneath another leaf is one class of the world built whole, numbered
		// where it is met first: a leaf that reaches another leaf, or a class the world read itself, is walked instead, with
		// the rows between, and every other leaf still reads.
		var rowsOfLeaves = Set<Int32>()
		var passClassesOfLeaves = [Int]()
		for owner in membersByClass.indices {
			if let passClass = leafSkeleton(ofClass: owner)?.passClass, let row = classes[passClass].row, !readsRowAsCall(row) {
				passClassesOfLeaves.append(passClass)
				rowsOfLeaves.insert(row)
			}
		}
		// A leaf descendant whose class starts as a leaf's class does could share that leaf's class in the world built whole,
		// which can take as a parameter what the leaf reads from the root: the pass names the two apart.
		let headersOfLeaves = Set(passClassesOfLeaves.compactMap { classes[$0].header })
		var descendantByPassClass = [Int: Int]()
		classPositions = []
		leafDescendants = []
		leafDescendantsByClass = [:]
		var position = 0
		for owner in membersByClass.indices {
			classPositions.append(position)
			position += 1
			guard let skeleton = leafSkeleton(ofClass: owner) else { continue }
			// A row the world calls from elsewhere names nothing beneath it and meets no class.
			guard classes[skeleton.passClass].row.map(readsRowAsCall) != true else {
				leafDescendantsByClass[owner] = leafDescendants.count..<leafDescendants.count
				continue
			}
			// A leaf whose class starts as a body the world reads could share that body's class.
			if classes[skeleton.passClass].header.map(headersOfReadBodies.contains) == true, let row = classes[skeleton.passClass].row {
				rowsToWalk.insert(row)
				walkedPassClasses.append(skeleton.passClass)
			}
			let first = leafDescendants.count
			// The walk reads a row’s statements in order, each one’s beneath it before the next.
			var pending = classes[skeleton.passClass].calleeClasses.compactMap(\.self).reversed().map { (passClass: $0, parent: skeleton.passClass) }
			var parentByPassClass = [Int: Int]()
			while let (passClass, parent) = pending.popLast() {
				guard descendantByPassClass[passClass] == nil else { continue }
				let prelaidClass = classes[passClass]
				parentByPassClass[passClass] = parent
				guard prelaidClass.row != nil, prelaidClass.header.map({ headersOfReadBodies.contains($0) || headersOfLeaves.contains($0) }) != true, prelaidClass.row.map(rowsOfLeaves.contains) != true else {
					// A leaf met beneath another is walked too: two leaves of one row would each declare its function.
					var walked: Int? = passClass
					while let next = walked {
						if let row = classes[next].row {
							rowsToWalk.insert(row)
							walkedPassClasses.append(next)
						}
						walked = parentByPassClass[next]
					}
					break
				}
				descendantByPassClass[passClass] = leafDescendants.count
				leafDescendants.append(LeafDescendantClass(passClass: passClass, position: position))
				position += 1
				pending += prelaidClass.calleeClasses.compactMap(\.self).reversed().map { (passClass: $0, parent: passClass) }
			}
			leafDescendantsByClass[owner] = first..<leafDescendants.count
		}
		leafDescendantByPassClass = descendantByPassClass
		guard !rowsToWalk.isEmpty else { return [] }
		return Self.closingRowsToWalk(rowsToWalk, walkedPassClasses: walkedPassClasses, passClassesOfLeaves: passClassesOfLeaves, headersOfReadBodies: headersOfReadBodies, classes: classes, readsRowAsCall: readsRowAsCall)
	}

	/// `rowsToWalk` with every row the layout that walks them would find to walk too, said of the pass’s classes: a walked
	/// row’s body is read, so its class’s header joins the headers of read bodies and the rows it calls become leaves, and
	/// a leaf whose class or whose descendants meet a read header or another leaf’s row is walked in turn, as is a leaf
	/// whose descendant meets a leaf’s header. The world’s own
	/// classes can still tell a later layout of another row to walk, which walks it then.
	static func closingRowsToWalk(_ rowsToWalk: Set<Int32>, walkedPassClasses: [Int], passClassesOfLeaves: [Int], headersOfReadBodies: Set<StructuralKeyParts.Part>, classes: [PrelaidClass], readsRowAsCall: (Int32) -> Bool) -> Set<Int32> {
		var walked = rowsToWalk
		var headers = headersOfReadBodies
		var leaves = passClassesOfLeaves
		var newlyWalked = walkedPassClasses
		var read = Set<Int>()
		while !newlyWalked.isEmpty {
			// What the walk of the newly walked rows reads, and the rows it calls, which become leaves.
			var pending = newlyWalked
			newlyWalked = []
			while let passClass = pending.popLast() {
				guard read.insert(passClass).inserted else { continue }
				if let header = classes[passClass].header {
					headers.insert(header)
				}
				for callee in classes[passClass].calleeClasses.compactMap(\.self) {
					if let row = classes[callee].row, !walked.contains(row) {
						leaves.append(callee)
					} else {
						pending.append(callee)
					}
				}
			}
			var rowsOfLeaves = Set<Int32>()
			var leavesToCheck = [Int]()
			var checkedLeaves = Set<Int>()
			for leaf in leaves where checkedLeaves.insert(leaf).inserted {
				guard let row = classes[leaf].row, !walked.contains(row), !readsRowAsCall(row) else { continue }
				guard rowsOfLeaves.insert(row).inserted, classes[leaf].header.map(headers.contains) != true else {
					newlyWalked.append(leaf)
					continue
				}
				leavesToCheck.append(leaf)
			}
			let headersOfLeaves = Set(leavesToCheck.compactMap { classes[$0].header })
			var reached = Set<Int>()
			for leaf in leavesToCheck {
				var beneath = classes[leaf].calleeClasses.compactMap(\.self).map { (passClass: $0, parent: leaf) }
				var parentByPassClass = [Int: Int]()
				while let (passClass, parent) = beneath.popLast() {
					guard reached.insert(passClass).inserted else { continue }
					parentByPassClass[passClass] = parent
					let descendant = classes[passClass]
					guard descendant.row.map(readsRowAsCall) != true else { continue }
					guard descendant.row != nil, descendant.header.map({ headers.contains($0) || headersOfLeaves.contains($0) }) != true, descendant.row.map({ walked.contains($0) || rowsOfLeaves.contains($0) }) != true else {
						var chain: Int? = passClass
						while let next = chain {
							newlyWalked.append(next)
							chain = parentByPassClass[next]
						}
						break
					}
					beneath += descendant.calleeClasses.compactMap(\.self).map { (passClass: $0, parent: passClass) }
				}
			}
			newlyWalked = newlyWalked.filter { classes[$0].row.map { walked.insert($0).inserted } ?? true }
		}
		return walked
	}

	/// The leaf descendants each class reached as a leaf calls, by statement, and each leaf descendant's.
	private func descendantCallees(ofPassClass passClass: Int) -> [Int?] {
		prelaidRows?.classes[passClass].calleeClasses.map { $0.flatMap { leafDescendantByPassClass[$0] } } ?? []
	}

	/// Declares each leaf descendant's function where the walk into the rows would: in the root's body, before the
	/// statement of the first leaf that reaches it.
	mutating func placeLeafDescendants() {
		for owner in membersByClass.indices {
			guard let skeleton = leafSkeleton(ofClass: owner) else { continue }
			var pending = descendantCallees(ofPassClass: skeleton.passClass).compactMap(\.self)
			var reached = Set<Int>()
			while let descendant = pending.popLast() {
				guard reached.insert(descendant).inserted else { continue }
				leafDescendants[descendant].placementIndex = min(leafDescendants[descendant].placementIndex, placementIndex[owner])
				pending += descendantCallees(ofPassClass: leafDescendants[descendant].passClass).compactMap(\.self)
			}
		}
		hoistedLeafDescendants = [CallSite: [Int]]()
		for descendant in leafDescendants.indices {
			hoistedLeafDescendants[CallSite(owner: 0, index: leafDescendants[descendant].placementIndex), default: []].append(descendant)
		}
	}

	/// Marks each leaf descendant `@Sendable` as the walk into the rows would: where its function is of itself, or a function
	/// that calls it is.
	mutating func decorateLeafDescendants() {
		guard let classes = prelaidRows?.classes else { return }
		var pending = [Int]()
		for descendant in leafDescendants.indices where classes[leafDescendants[descendant].passClass].isSendableOfItself {
			pending.append(descendant)
		}
		for owner in membersByClass.indices where isDecorated[owner] {
			guard let skeleton = leafSkeleton(ofClass: owner) else { continue }
			pending += descendantCallees(ofPassClass: skeleton.passClass).compactMap(\.self)
		}
		while let descendant = pending.popLast() {
			guard !leafDescendants[descendant].isDecorated else { continue }
			leafDescendants[descendant].isDecorated = true
			pending += descendantCallees(ofPassClass: leafDescendants[descendant].passClass).compactMap(\.self)
		}
	}

	/// The names the layout reserves for the leaf descendants' calls.
	func leafDescendantReservedNames() -> [String] {
		guard let classes = prelaidRows?.classes else { return [] }
		return leafDescendants.flatMap { classes[$0.passClass].reservedParameterNames }
	}

	/// The leaf descendants whose classes stand right after `owner` in the order the walk would first reach a member.
	func leafDescendantsFollowing(_ owner: Int) -> Range<Int> {
		leafDescendantsByClass[owner] ?? leafDescendants.count..<leafDescendants.count
	}

	/// The reference to each leaf descendant's function, which its text replaces once every layout is done.
	func leafDescendantReference(_ descendant: Int) -> RowReference? {
		guard let prelaidClass = prelaidRows?.classes[leafDescendants[descendant].passClass], let row = prelaidClass.row else { return nil }
		return RowReference(
			key: RowTextKey(row: row, isSendable: leafDescendants[descendant].isDecorated, parameters: prelaidClass.parameters),
			ownName: leafDescendants[descendant].functionName,
			calleeNames: descendantCallees(ofPassClass: leafDescendants[descendant].passClass).map { $0.map { leafDescendants[$0].functionName } },
			isLeafDescendant: true,
		)
	}

	/// The functions declared before `site`, a statement of the root's body: its classes' and the leaf descendants', ordered
	/// as `computePlacement()` orders them, by the first reach of their cycle and then by their own.
	func hoistedFunctionCode(at site: CallSite, functionCode: [GeneratedCode]) -> [GeneratedCode] {
		let functions = hoistedFunctions[site] ?? []
		guard let descendants = hoistedLeafDescendants[site] else { return functions.map { functionCode[$0] } }
		let ordered = functions.map { (order: [classPositions[firstClassOfComponent[$0]], classPositions[$0]], code: functionCode[$0]) }
			+ descendants.map { (order: [leafDescendants[$0].position, leafDescendants[$0].position], code: leafDescendantFunctionCode[$0]) }
		return ordered.sorted { $0.order.lexicographicallyPrecedes($1.order) }.map(\.code)
	}
}
