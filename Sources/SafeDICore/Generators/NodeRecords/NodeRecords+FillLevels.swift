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

/// The scope values a call that fills builders hands down its levels (step 3, row 1): the struct of each level of the
/// calling seam's own enums that a fill inside the call reads (`SeamHoles.innerScopes(at:innerKey:)`), made from the
/// calling seam's signature and the call's node, with no `Scope` and no name the call allocates. Empty for a call a root
/// that is no seam makes, whose tree holds no hole.
struct FillInnerScopes: Sendable {
	/// What each fill of the call takes after its case's values: one parameter per struct of the calling seam's levels that
	/// the inner seam hands the fill, in the order of their names. One entry per case the call fills, in the order of the
	/// call's hole arguments, keyed by the case (`ScopeGenerator.fillCaseKey(of:)`).
	let fills: [Fill]
	/// For each enum of the called seam, in the order the called seam declares them, the name of the scope value its
	/// dispatcher is handed, and the structs a level function of it takes where the call's case returns the called
	/// seam's struct (`FillDispatcher.innerScopeName`, `FillDispatcher.carriedInnerScopes`); an enum with neither is left out.
	let enums: [Enum]
	/// The path of the call from the root of the calling seam's tree, and that seam's holes, which the dispatchers read
	/// the structs a call hands its root dispatcher from (`FillDispatchers`); `nil` for a call a root that is no seam makes.
	fileprivate let callingSeam: (callPath: [Property], seamHoles: SeamHoles)?

	struct Fill: Hashable, Sendable {
		let caseKey: String
		/// The key of the fill of the case's first place (`ScopeGenerator.fillKey(of:)`), which the dispatchers' cases name.
		let fillKey: String
		let innerScopeParameters: [Field]
	}

	struct Enum: Hashable, Sendable {
		let key: SeamSignature.ScopeEnum.Key
		let innerScopeName: String?
		/// `nil` where the call's case returns no struct of the called seam.
		let carriedInnerScopes: [Field]?
	}

	/// A parameter, compared by its label and type.
	struct Field: Hashable, Sendable {
		let label: String
		let type: TypeDescription
	}

	/// Whether some node above `declaration` along some path from the root is a fill. Read from the world's parents
	/// (`TypeFactsWorld.parents(of:)`): a map of every node's callers made for each call grew with the calls times the world.
	static func isInsideFill(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordFillFacts & NodeRecordParentFacts) -> Bool {
		var visited = Set<DeclarationID>()
		var stack = world.parents(of: declaration).map(\.parent)
		while let ancestor = stack.popLast() {
			guard visited.insert(ancestor).inserted else { continue }
			if world.construction(of: ancestor) == .fill {
				return true
			}
			stack.append(contentsOf: world.parents(of: ancestor).map(\.parent))
		}
		return false
	}

	/// Whether a call among `ancestors`, the nodes above `call`, reaches a level of a seam `call` reaches too. A seam call's
	/// edges are its fills, so every call above `call` encloses it in a fill.
	static func reentersEnclosingCall(_ call: DeclarationID, ancestors: some Sequence<DeclarationID>, in world: some NodeRecordVariantFacts) -> Bool {
		guard let calledBuilders = world.scope(of: call).calledBuilders else { return false }
		// A level is reached in either form: a `@Sendable` builder of the call can reuse an enclosing call's plain level.
		let levels = Set(calledBuilders.scopeEnums.map { ReachedLevel(seamType: $0.key.seamType, holeType: $0.key.holeType, describedType: $0.key.describedType) })
		return ancestors.contains { ancestor in
			world.scope(of: ancestor).calledBuilders?.scopeEnums.contains { levels.contains(ReachedLevel(seamType: $0.key.seamType, holeType: $0.key.holeType, describedType: $0.key.describedType)) } ?? false
		}
	}

	/// A level of a seam, in either form (`SeamSignature.ScopeEnum.Key` without `isSendable`).
	private struct ReachedLevel: Hashable {
		let seamType: TypeDescription
		let holeType: SeamSignature.HoleType
		let describedType: TypeDescription?
	}

}

