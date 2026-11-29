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

/// Whether node records refuse a root, decided from facts of the declarations its world reaches before anything is
/// built for it: whether a declaration beneath the root holds a kind node records refuse, folded once per declaration
/// for the module, children before parents, over the declarations' own edges (`TypeFactsDeclaration.edges`), the walk a
/// world's graph takes. A root the fold refuses keeps its tree and builds no world, so, where the mock worlds are not
/// shared, it costs exactly its tree; where they are, the driver builds its top graph before it is asked. Each kind's
/// predicate reads the declaration alone and comes from the kind's owner with its lift; today it holds one, a mock
/// root's node whose construction takes a value no record makes (`NodeRecordRefusal.mockDefaultValuedParameter`, site
/// A, `NodeRecords.mockOverrideDischargesAndRefusals(of:in:)`). The fold never refuses a root its records lay out,
/// which a test observing node records checks (`NodeRecordsObservation.refusalFoldObserver`).
///
/// A declaration's bit is a fact of the graph beneath it, the same whichever root reaches it first, so a root's answer
/// never depends on the order the roots are asked in. It holds one bit per declaration the roots asked about reach, and
/// lives as long as its owner, the module's mock generation (`generateMockCode`), which drops it when it returns.
struct TypeFactsRefusalFold {
	init() {}

	/// Whether a declaration of the mock root's world `root` roots, other than the root, holds a kind node records refuse
	/// in a mock root's world.
	mutating func refusesMockRoot(rootedAt root: ConstructionScope) -> Bool {
		TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false).edges.contains { edge in
			refusesSubtree(of: edge.target)
		}
	}

	/// Whether `declaration`, a node of a mock root's world other than its root, is one whose override node records refuse
	/// (`NodeRecords.mockOverrideDischargesAndRefusals(of:in:)`): a type built with a construction function that takes a
	/// value no record makes (`NodeRecords.passesValueNoRecordMakes(_:given:)`). A leaf, a fill, and a call of a seam or of
	/// another module's public mock build no type with such a function.
	static func refusesInMockRootWorld(_ declaration: TypeFactsDeclaration) -> Bool {
		let scope = declaration.scope
		guard declaration.key.leaf == .none, !declaration.key.isFill, scope.seamCall == nil, scope.publicMockCall == nil else { return false }
		let instantiable = scope.instantiable
		let construction = (TypeFactsGraph.construction(of: declaration, forMockGeneration: true) == .handWrittenMock ? instantiable.mockInitializer : nil) ?? instantiable.initializer
		return construction.map { NodeRecords.passesValueNoRecordMakes($0, given: instantiable.dependencies) } ?? false
	}

	/// Whether `start` or a declaration beneath it is one `refusesInMockRootWorld(_:)` refuses. The declarations not yet
	/// folded are walked once, iteratively, as strongly connected components (Tarjan's), each finished after every
	/// component it reaches, so a cycle's members share one bit.
	private mutating func refusesSubtree(of start: TypeFactsDeclaration) -> Bool {
		if let known = subtreeRefusesByKey[start.key] {
			return known
		}
		var visitIndexByKey = [TypeFactsDeclaration.Key: Int]()
		var keys = [TypeFactsDeclaration.Key]()
		var lowLinks = [Int]()
		var refuses = [Bool]()
		var componentStack = [Int]()
		var frames = [(visit: Int, targets: [TypeFactsDeclaration], nextTarget: Int)]()
		func open(_ declaration: TypeFactsDeclaration) {
			let visit = keys.count
			visitIndexByKey[declaration.key] = visit
			keys.append(declaration.key)
			lowLinks.append(visit)
			refuses.append(Self.refusesInMockRootWorld(declaration))
			componentStack.append(visit)
			frames.append((visit: visit, targets: declaration.edges.map(\.target), nextTarget: 0))
		}
		open(start)
		defer {
			GenerationWork.record(keys.count, by: .foldingMockRootRefusals)
		}
		while let frame = frames.last {
			if frame.nextTarget < frame.targets.count {
				frames[frames.count - 1].nextTarget += 1
				let target = frame.targets[frame.nextTarget]
				if let known = subtreeRefusesByKey[target.key] {
					refuses[frame.visit] = refuses[frame.visit] || known
				} else if let visit = visitIndexByKey[target.key] {
					// Every declaration visited and not yet folded is on the stack: its component is still open.
					lowLinks[frame.visit] = min(lowLinks[frame.visit], visit)
				} else {
					open(target)
				}
			} else {
				frames.removeLast()
				if let parent = frames.last {
					lowLinks[parent.visit] = min(lowLinks[parent.visit], lowLinks[frame.visit])
				}
				guard lowLinks[frame.visit] == frame.visit else { continue }
				var members = [Int]()
				while let member = componentStack.popLast() {
					members.append(member)
					if member == frame.visit {
						break
					}
				}
				let componentRefuses = members.contains { refuses[$0] }
				for member in members {
					subtreeRefusesByKey[keys[member]] = componentRefuses
				}
				if let parent = frames.last {
					refuses[parent.visit] = refuses[parent.visit] || componentRefuses
				}
			}
		}
		return subtreeRefusesByKey[start.key] ?? false
	}

	/// Each declaration folded, by its key, and whether it or a declaration beneath it is refused.
	private var subtreeRefusesByKey = [TypeFactsDeclaration.Key: Bool]()
}
