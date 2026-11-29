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
	/// The name the class's function is claimed under before the allocator names it apart.
	let functionBaseName: String
	/// The names of the parameters the representative's calls hand it, which every layout reserves.
	let reservedParameterNames: [String]
	/// Whether a member's function is `@Sendable` of itself.
	let isSendableOfItself: Bool
	/// What the row's function text depends on beyond its row and its mark (`RowTextKey.parameters`).
	let parameters: [String]
	/// The class each statement of the class's body calls, by statement, `nil` for a statement that calls none.
	let calleeClasses: [Int?]
	/// The locals the class's calls bind before calling, in the order the layout claims them: each statement's, by the
	/// parameter its callee takes.
	let boundArguments: [(statement: Int, parameterName: String)]
	/// What the class's structural key starts with, as text: a body a world reads itself that starts alike may share its
	/// class.
	let header: String?
}

/// A class a world names without reading it, beneath a row it reads as a leaf: which class of the module's pass it is, and
/// what the world names and marks of it.
struct LeafDescendantClass {
	let passClass: Int
	/// Where the class stands among the world's classes in the order the walk would first reach a member.
	let position: Int
	var isDecorated = false
	var functionName = ""
	var boundArgumentNames = [Int: [String: String]]()
	/// The statement of the world's root body the class's function is declared before.
	var placementIndex = Int.max
}

extension TypeKeyLayout {
	/// Each class of this layout, said as `PrelaidClass`, by class.
	func prelaidClasses() -> [PrelaidClass] {
		membersByClass.indices.map { owner in
			let representative = representative(of: owner)
			let firstMember = owner == 0 ? 0 : membersByClass[owner][0]
			var boundArguments = [(statement: Int, parameterName: String)]()
			for (index, statement) in statements(ofClass: owner).enumerated() where calleeClass(of: statement) != nil {
				for argument in passedArguments(ofStatementAt: index, inBody: firstMember) where argument.bindsBeforeCall {
					boundArguments.append((index, argument.parameterName))
				}
			}
			return PrelaidClass(
				row: representative?.row,
				functionBaseName: representative.map { ScopeGenerator.functionName(toBuildPropertyNamed: $0.property.label) } ?? "",
				reservedParameterNames: representative?.passedArguments.map(\.parameterName) ?? [],
				isSendableOfItself: owner != 0 && membersByClass[owner].contains { bodies[$0].record?.isSendable == true },
				parameters: owner == 0 ? [] : parameterSignature(ofClass: owner),
				calleeClasses: statements(ofClass: owner).map(calleeClass(of:)),
				boundArguments: boundArguments,
				header: owner == 0 ? nil : structuralHeaderText(of: firstMember),
			)
		}
	}

	/// The text of `body`'s structural header in its family, which two layouts compare.
	func structuralHeaderText(of body: Int) -> String? {
		structuralHeaderPart(of: body, isInSendableFamily: bodies[body].isInSendableFamily).map { String(describing: $0) }
	}

	/// The skeleton of the row `owner`'s members are read as a leaf of, or `nil` for a class whose bodies this layout read.
	func leafSkeleton(ofClass owner: Int) -> RowSkeleton? {
		guard owner != 0, leafBodies.contains(membersByClass[owner][0]) else { return nil }
		return skeletonsByBody[membersByClass[owner][0]]
	}

	/// Each class of the module's pass beneath the rows this layout reads as leaves, in the order a walk into them would
	/// first reach a member, each placed in the order of the world's classes right after the leaf that first reaches it;
	/// `false` where a world's own class could share a class with one, which only a walk into the rows tells apart.
	mutating func readLeafDescendants() -> Bool {
		guard !leafBodies.isEmpty, let classes = prelaidRows?.classes else { return true }
		// A body this layout reads stands for a leaf's whole class or for none of it.
		for owner in membersByClass.indices.dropFirst() where membersByClass[owner].contains(where: leafBodies.contains) {
			guard membersByClass[owner].allSatisfy(leafBodies.contains) else { return false }
		}
		var rowsOfReadClasses = Set<Int32>()
		var headersOfReadBodies = Set<String>()
		for owner in membersByClass.indices.dropFirst() where leafSkeleton(ofClass: owner) == nil {
			if let row = representative(of: owner)?.row {
				rowsOfReadClasses.insert(row)
			}
			for member in membersByClass[owner] where skeletonsByBody[member] == nil {
				if let header = structuralHeaderText(of: member) {
					headersOfReadBodies.insert(header)
				}
			}
		}
		// A row the world reads as a leaf and also meets beneath another leaf is one class of the world built whole, numbered
		// where it is met first: a world whose leaves reach one another walks the rows instead.
		let passClassesOfLeaves = Set(membersByClass.indices.compactMap { leafSkeleton(ofClass: $0)?.passClass })
		var descendantByPassClass = [Int: Int]()
		classPositions = []
		leafDescendants = []
		leafDescendantsByClass = [:]
		var position = 0
		for owner in membersByClass.indices {
			classPositions.append(position)
			position += 1
			guard let skeleton = leafSkeleton(ofClass: owner) else { continue }
			let first = leafDescendants.count
			// The walk reads a row's statements in order, each one's beneath it before the next.
			var pending = Array(classes[skeleton.passClass].calleeClasses.compactMap(\.self).reversed())
			while let passClass = pending.popLast() {
				guard descendantByPassClass[passClass] == nil else { continue }
				let prelaidClass = classes[passClass]
				guard let row = prelaidClass.row, !rowsOfReadClasses.contains(row), prelaidClass.header.map(headersOfReadBodies.contains) != true, !passClassesOfLeaves.contains(passClass) else { return false }
				descendantByPassClass[passClass] = leafDescendants.count
				leafDescendants.append(LeafDescendantClass(passClass: passClass, position: position))
				position += 1
				pending += prelaidClass.calleeClasses.compactMap(\.self).reversed()
			}
			leafDescendantsByClass[owner] = first..<leafDescendants.count
		}
		leafDescendantByPassClass = descendantByPassClass
		return true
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
		hoistedLeafDescendants = [:]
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

	/// Claims the bound locals of the calls a leaf or a leaf descendant of the pass class `passClass` makes, apart from every
	/// other name, named after the function each calls and the parameter: by statement and parameter.
	func claimedLeafBoundArguments(ofPassClass passClass: Int, allocator: inout GeneratedNameAllocator) -> [Int: [String: String]] {
		guard let classes = prelaidRows?.classes else { return [:] }
		let callees = descendantCallees(ofPassClass: passClass)
		var names = [Int: [String: String]]()
		for (statement, parameterName) in classes[passClass].boundArguments {
			let calleeName = callees[statement].map { leafDescendants[$0].functionName } ?? ""
			names[statement, default: [:]][parameterName] = allocator.claim("\(calleeName)__\(parameterName)".spelledAsJoinedIdentifier)
		}
		return names
	}

	/// The reference to each leaf descendant's function, which its text replaces once every layout is done.
	func leafDescendantReference(_ descendant: Int) -> RowReference? {
		guard let prelaidClass = prelaidRows?.classes[leafDescendants[descendant].passClass], let row = prelaidClass.row else { return nil }
		return RowReference(
			key: RowTextKey(row: row, isSendable: leafDescendants[descendant].isDecorated, parameters: prelaidClass.parameters),
			ownName: leafDescendants[descendant].functionName,
			calleeNames: descendantCallees(ofPassClass: leafDescendants[descendant].passClass).map { $0.map { leafDescendants[$0].functionName } },
			boundLocals: leafDescendants[descendant].boundArgumentNames,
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
