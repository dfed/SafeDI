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

/// Where a seam's tree reads `SeamHoles`: an edge of the seam's declaration graph, with what a binding at the edge can
/// depend on beyond the edge itself. A scope under construction gets its edge from its parent, O(1) per child, with no
/// path held.
struct SeamHolesEdge: Hashable, Sendable {
	/// The scope the edge leaves.
	enum Node: Hashable, Sendable {
		/// The seam's root.
		case seamRoot
		/// The root of a fill, for an edge inside a fill whose root builds no declaration of the seam's graph.
		case fillRoot
		/// The scope that builds the declaration.
		case declaration(ScopeGenerator.BuiltDeclaration)
	}

	/// The scope the edge leaves.
	let node: Node
	/// The property the edge builds.
	let property: Property
	/// The concrete type the edge builds `property` as, or `nil` for a hole, which builds no scope.
	let concreteType: TypeDescription?
	/// Whether a binding of the edge is in the `Sendable` family, as `SeamScopeEnumsByType.BindingNode.isSendableEnum` is
	/// decided: beneath a `@Sendable` builder function (one a cycle closer makes so included), a `@Sendable` fill, or a
	/// `Sendable` wrapper.
	let isInSendableFamily: Bool
	/// The innermost fill enclosing the edge, `nil` outside every fill.
	let fill: SeamHolesFill?
}

/// A fill enclosing an edge of a seam's graph: the call whose fill it is, and the case it fills.
struct SeamHolesFill: Hashable, Sendable {
	/// The declaration of the call.
	let call: ScopeGenerator.BuiltDeclaration
	/// The key of the enum whose case the fill fills.
	let caseKey: SeamSignature.ScopeEnum.Key
	/// The case's name as its property spells it, as bytes, so two names compare by their bytes and never by `String`'s
	/// canonical equivalence.
	let caseNameBytes: [UInt8]

	init(call: ScopeGenerator.BuiltDeclaration, caseKey: SeamSignature.ScopeEnum.Key, caseName: String) {
		self.call = call
		self.caseKey = caseKey
		caseNameBytes = Array(caseName.utf8)
	}
}

/// A handle of the names claimed above an edge that a member binding there is named apart from
/// (`SeamScopeEnumsByType.memberBindingNames(of:reservedNames:)`), interned once per distinct set of claims and handed
/// down to each child in O(1).
struct NameScopeID: Hashable, Sendable {
	let raw: Int32

	/// The scope of the seam's root, beneath no claim.
	static let root = NameScopeID(raw: 0)
}

/// Where a seam's tree reads what `SeamHoles` names: an edge, with the names claimed above it.
struct SeamHolesKey: Hashable, Sendable {
	let edge: SeamHolesEdge
	let nameScope: NameScopeID
}

/// Names the member bindings of a seam's tree from the names claimed above each edge, as
/// `SeamScopeEnumsByType.memberBindingNames(of:reservedNames:)` names them: a walk of the seam's keys from the root asks
/// `scope(beneath:claiming:)` on the way down and `name(stem:caseName:in:)` at each member a key binds. A binding's name
/// is its base name, `__safeDI_<stem>_<case>`, with `_` appended while a reserved name or a name bound above it has it:
/// the names beside it in its scope and beneath it never change it (`MemberBindingNameObservation`).
struct SeamMemberBindingNamer {
	init(reservedNames: Set<String>) {
		self.reservedNames = reservedNames
	}

	/// The scope beneath `parent` of an edge where `names` are bound: interned by the names it holds, so two edges with the
	/// same names above share one scope, whatever the paths above them.
	mutating func scope(beneath parent: NameScopeID, claiming names: Set<String>) -> NameScopeID {
		let claims = claimsByScope[Int(parent.raw)].union(names)
		guard claims.count > claimsByScope[Int(parent.raw)].count else { return parent }
		if let scope = scopeByClaims[claims] {
			return scope
		} else {
			let scope = NameScopeID(raw: Int32(claimsByScope.count))
			claimsByScope.append(claims)
			scopeByClaims[claims] = scope
			return scope
		}
	}

	/// The name of a member binding of the builder `stem` for the case `caseName` at an edge of `scope`.
	func name(stem: String, caseName: String, in scope: NameScopeID) -> String {
		name(base: ScopeGenerator.functionName(toBuildPropertyNamed: "\(stem)_\(caseName)"), in: scope)
	}

	/// `base`, with `_` appended while a reserved name, a name bound above an edge of `scope`, or one of `siblings`, the
	/// names bound at the edge before it, has it.
	func name(base: String, in scope: NameScopeID, besides siblings: Set<String> = []) -> String {
		let claims = claimsByScope[Int(scope.raw)]
		var name = base
		while reservedNames.contains(name) || claims.contains(name) || siblings.contains(name) {
			name = "\(name)_".spelledAsJoinedIdentifier
		}
		return name
	}

	// MARK: Private

	private let reservedNames: Set<String>
	/// The names claimed above each scope, by its raw value: the root's first, which holds none.
	private var claimsByScope: [Set<String>] = [[]]
	private var scopeByClaims: [Set<String>: NameScopeID] = [[]: .root]
}

/// Lets a test check each member binding name and each inner scope name of a seam's tree against the name
/// `SeamMemberBindingNamer` gives it on each of its paths, from the names bound above it, and for an inner scope the names
/// bound at its own call before it. Test only.
public enum MemberBindingNameObservation {
	/// Called for each member binding and each inner scope with today's name and the namer's name on each of its paths.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (_ todaysName: String, _ namersNames: [String]) -> Void>?
}
