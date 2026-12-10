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

/// Whether a mock may call the one builder of a mocked type its module would write (one builder per mocked type per
/// module, the release after the mock switch), read from what SafeDI reads today and from nothing else. A test observes
/// it (`MockHomeObservation`), and the module's pass of rows reads `typeRefusal(of:)` (`MockWorldsSharing.homes()`).
///
/// A home is a static function in the mocked type B's own extension, spelling B's `mockAttributes` as B's `mock()`
/// spells them, so it has the isolation B's extension has, however B got it. A mock that builds B calls B's home where
/// all four conditions hold, and builds B inline as today where one does not:
/// 1. B's construction (its initializer, `instantiate()`, or the hand-written mock a generated mock calls) is not spelled
///    `nonisolated`: a main-actor B's nonisolated initializer can be called from a nonisolated mock, its home cannot.
/// 2. The calling mock spells the same attributes as B's, compared as text, none and none alike.
/// 3. The call is not inside a `@Sendable` function: a home on the main actor cannot be called from one. Inside one, B has
///    a `nonisolated` home of the `@Sendable` family instead (`MockBuilderHome.isSendable`) where B spells no
///    `mockAttributes`, whichever its construction and its caller's attributes: generated code spells the function
///    `@Sendable nonisolated`, so what it builds inline already compiles in a `nonisolated` function.
/// 4. The module run writes B's own `mock()`, the witness that B's extension, with B's attributes, builds everything
///    beneath B as this module sees it. A type another module mocks has no home here.
///
/// The claim the conditions carry: wherever building B inline compiles in the caller, calling B's home compiles.
enum MockHome {
	/// Why a mocked type has no home (condition 1), or `nil` where it has one.
	enum TypeRefusal: String, Sendable {
		case constructionSpelledNonisolated
	}

	/// Why a mock builds a mocked type inline rather than calling its home.
	enum CallRefusal: String, Sendable {
		/// Condition 4: this module run writes no `mock()` of the type.
		case notMockedByThisModule
		/// Condition 1.
		case constructionSpelledNonisolated
		/// Condition 2.
		case attributesDiffer
		/// Condition 3: inside a `@Sendable` function, the type spells `mockAttributes`.
		case insideSendableFunction
	}

	/// Why `instantiable`, mocked by this module run, has no home, or `nil` where it has one. The construction a mock
	/// calls is spelled `nonisolated` where its spelled attributes end with the modifier (`Initializer.spelledAttributes`),
	/// which no attribute's text can end with: an attribute starts with `@` and ends with its name or a parenthesis.
	static func typeRefusal(of instantiable: Instantiable) -> TypeRefusal? {
		let construction = instantiable.mockInitializer ?? instantiable.initializer
		guard let spelledAttributes = construction?.spelledAttributes,
		      spelledAttributes == nonisolatedModifier || spelledAttributes.hasSuffix(" \(nonisolatedModifier)")
		else { return nil }
		return .constructionSpelledNonisolated
	}

	/// What the mock of `caller` does at each place its world `world` builds a type: calls that type's home, or builds it
	/// inline and why, once for each type and each of the two positions (outside or inside a `@Sendable` function), in
	/// the order of the types' descriptions. Beneath a type whose home it calls it builds nothing: that home builds it, as
	/// the type's own mock does, which reports it. `mockedTypes` are the concrete types whose `mock()` this module run
	/// writes. Visits each declaration at most twice, once in each position, and each edge as often.
	static func calls(of caller: Instantiable, inWorld world: TypeFactsGraph, mockedTypes: Set<TypeDescription>) -> [Call] {
		var visited = Set<Position>()
		var positionsToVisit = [Position(declaration: 0, isInsideSendableFunction: false)]
		visited.insert(positionsToVisit[0])
		var calls = Set<Call>()
		while let position = positionsToVisit.popLast() {
			for edge in world.edgeFacts(from: position.declaration) where !edge.isCallEdge {
				let child = Position(
					declaration: edge.child,
					isInsideSendableFunction: position.isInsideSendableFunction || opensSendableFunction(edge.opens),
				)
				guard visited.insert(child).inserted else { continue }
				switch world.kind(of: child.declaration) {
				case .alias, .hole:
					positionsToVisit.append(child)
				case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
					let instantiable = world.scope(of: child.declaration).instantiable
					let refusal = refusal(ofCallTo: instantiable, from: caller, isInsideSendableFunction: child.isInsideSendableFunction, mockedTypes: mockedTypes)
					calls.insert(Call(calledType: instantiable.concreteInstantiable, isInsideSendableFunction: child.isInsideSendableFunction, refusal: refusal))
					// What a home builds is its own type's mock's to report, as that mock's root sees it: the mock that calls
					// the home builds nothing beneath it.
					if refusal != nil {
						positionsToVisit.append(child)
					}
				}
			}
		}
		return calls.sorted {
			($0.calledType.asSource, $0.isInsideSendableFunction ? 1 : 0) < ($1.calledType.asSource, $1.isInsideSendableFunction ? 1 : 0)
		}
	}

	/// One type a mock builds, in one position, and why it builds it inline, or `nil` where it calls the type's home.
	struct Call: Hashable, Sendable {
		let calledType: TypeDescription
		let isInsideSendableFunction: Bool
		let refusal: CallRefusal?
	}

	// MARK: Private

	private static let nonisolatedModifier = "nonisolated"

	private struct Position: Hashable {
		let declaration: DeclarationID
		let isInsideSendableFunction: Bool
	}

	/// Whether an edge builds its child inside a `@Sendable` function: a `Sendable` wrapper's builder, or a function a fill
	/// makes `@Sendable`.
	private static func opensSendableFunction(_ opened: TypeFactsFunctionOpened) -> Bool {
		switch opened {
		case .none, .instantiatorBuilder:
			false
		case .sendableInstantiatorBuilder, .sendableLazyWrapper, .otherSendableFunction:
			true
		}
	}

	private static func refusal(ofCallTo called: Instantiable, from caller: Instantiable, isInsideSendableFunction: Bool, mockedTypes: Set<TypeDescription>) -> CallRefusal? {
		guard mockedTypes.contains(called.concreteInstantiable) else { return .notMockedByThisModule }
		guard !isInsideSendableFunction else { return called.mockAttributes.isEmpty ? nil : .insideSendableFunction }
		switch typeRefusal(of: called) {
		case .constructionSpelledNonisolated:
			return .constructionSpelledNonisolated
		case nil:
			break
		}
		guard called.mockAttributes == caller.mockAttributes else { return .attributesDiffer }
		return nil
	}
}

/// What a test observes of `MockHome`: for each mock root the module run lowers, what its mock does at each type it builds.
public enum MockHomeObservation {
	/// Handed each mock root's calls, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockHomeReport) -> Void>?
}

/// One type a mock root's mock builds, in one position, and whether it calls that type's home (`MockHome`).
public struct MockHomeReport: Sendable, Equatable {
	public init(caller: String, calledType: String, isInsideSendableFunction: Bool, outcome: String) {
		self.caller = caller
		self.calledType = calledType
		self.isInsideSendableFunction = isInsideSendableFunction
		self.outcome = outcome
	}

	/// The outcome of a call of the type's home.
	public static let callsHome = "calls home"

	public let caller: String
	public let calledType: String
	public let isInsideSendableFunction: Bool
	/// `callsHome`, or why the type is built inline (`MockHome.CallRefusal`).
	public let outcome: String
}
