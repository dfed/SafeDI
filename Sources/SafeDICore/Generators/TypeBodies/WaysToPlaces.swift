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

/// Which of a module's declarations lead to an open place of a library's own tree, a place no type of the module fills, and
/// which loops of declarations have a `Sendable` way around them. Found once for the module, in one walk over its
/// declarations and the calls between them, whatever the number of its libraries.
struct WaysToPlaces {
	init(in declarations: TypeFactsModuleDeclarations) {
		let count = declarations.graph.nodes.count
		var parents = [[Int]](repeating: [], count: count)
		var children = [Set<Int>](repeating: [], count: count)
		var sendableEdges = [(parent: Int, child: Int)]()
		var toVisit = [Int]()
		for declaration in 0..<count {
			let node = declarations.graph.nodes[declaration]
			guard node.key.leaf == .none else { continue }
			var filledHoleTypes = Set<SeamSignature.HoleType>()
			var isPlaceHere = false
			for child in declarations.children(of: declaration) {
				let childNode = declarations.graph.nodes[child.declaration]
				switch childNode.key.leaf {
				case .hole:
					isPlaceHere = true
				case .alias:
					break
				case .none:
					guard !childNode.scope.isUnavailableDependency else { continue }
					if let hole = child.filledHole {
						filledHoleTypes.insert(hole.holeType)
					}
					parents[child.declaration].append(declaration)
					children[declaration].insert(child.declaration)
					if (child.filledHole?.property ?? childNode.property)?.propertyType.isSendable == true || child.filledHole?.isSendable == true {
						sendableEdges.append((declaration, child.declaration))
					}
				}
			}
			if isPlaceHere || node.scope.seamCall?.calledBuilders.builders.contains(where: { !filledHoleTypes.contains($0.enumKey.holeType) }) == true {
				toVisit.append(declaration)
			}
		}
		var leadsToPlace = [Bool](repeating: false, count: count)
		while let declaration = toVisit.popLast() {
			if !leadsToPlace[declaration] {
				leadsToPlace[declaration] = true
				toVisit += parents[declaration]
			}
		}
		self.leadsToPlace = leadsToPlace
		loops = ScopeGenerator.stronglyConnectedComponents(of: children)
		loopsWithSendableWay = Set(sendableEdges.lazy.filter { [loops] in loops[$0.parent] == loops[$0.child] }.map { [loops] in loops[$0.parent] })
	}

	/// Whether each declaration, by its index, builds an open place or leads to one.
	let leadsToPlace: [Bool]
	/// The loop each declaration is in, which declarations that lead to one another share.
	private let loops: [Int]
	private let loopsWithSendableWay: Set<Int>

	/// The library whose levels the body of `declaration` is handed where `caller`, whose declaration is `callerDeclaration`,
	/// builds it, or `nil` where it leads to no open place of one.
	///
	/// The first type of a loop reads the levels it is entered with. Where a way around the loop goes through a `Sendable`
	/// builder, every other type of the loop, and all that is built from there, reads those of `@Sendable` builders.
	func library(of declaration: Int, builtBy callerDeclaration: Int, in caller: TypeBody) -> TypeBody.Library? {
		guard var library = caller.library, leadsToPlace[declaration] else { return nil }
		if loops[declaration] == loops[callerDeclaration], loopsWithSendableWay.contains(loops[declaration]) {
			library.readsSendableLevels = true
		}
		return library
	}
}
