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

/// Who may still reach a value that generated code hands to an `actor`, which decides how the code hands it over. The one rule,
/// asked by every place that writes `sending` or gives a level to an actor:
///
/// Generated code calls a value new only where it made the value, or took it as `sending` itself. What someone else holds it takes
/// as a plain value and reads before it makes the actor, and the actor gets only what the code makes from it.
///
/// Swift 6.2.3 doesn’t find every breach of the rule. It takes what a closure returns for new, whatever the closure captures, so
/// a value that isn’t `Sendable` could go to an actor while the app keeps it, with no diagnostic. And where generated code says
/// `sending` of what its caller holds, Swift refuses the generated code itself (“sending 'up' risks causing data races”), also for
/// an app that shares nothing.
enum HolderOfValue: Sendable {
	/// Only the generated code that hands the value over: it made the value, or its caller gave the value away.
	case generatedCode
	/// Whoever handed the value to the generated code, or whoever wrote the closure that it comes from.
	case someoneElse

	/// Who holds a value of which `isGivenAway` says whether every caller gives it away.
	init(isGivenAway: Bool) {
		self = isGivenAway ? .generatedCode : .someoneElse
	}

	/// Who holds what an argument of `instantiable`’s construction is handed in a mock: an `actor`’s initializer takes each into
	/// its isolation, so a builder in place of the initializer is given each too. A hand-written mock is no initializer.
	init(ofArgumentsBuilding instantiable: Instantiable, usesMockInitializer: Bool) {
		self.init(isGivenAway: instantiable.declarationType == .actorType && !usesMockInitializer)
	}

	/// Who holds the level that the member of `enumCase` returns: the caller, but where the member says that it gives it away.
	/// A stored level stays with the struct that stores it.
	init(ofLevelReturnedBy enumCase: SeamSignature.ScopeEnum.Case, isStored: Bool) {
		self.init(isGivenAway: enumCase.isLevelSentToActor && !isStored)
	}

	/// `type` as a parameter or a result declares it.
	func spelling(_ type: TypeDescription) -> TypeDescription {
		switch self {
		case .generatedCode: .attributed(type, specifiers: [Self.keyword], attributes: [])
		case .someoneElse: type
		}
	}

	/// The type spelled `source` as a parameter or a result declares it.
	func spelling(_ source: String) -> String {
		switch self {
		case .generatedCode: "\(Self.keyword) \(source)"
		case .someoneElse: source
		}
	}

	/// Whether code that makes an `actor` reads what `use` reads before the closure of a wrapper of `wrapperType` that the actor
	/// takes. The closure would capture the member that returns the level, which came as a plain parameter, so someone else holds
	/// it. The level itself is no member’s result: whoever hands it over says who holds it. And a `Sendable` wrapper captures
	/// only what is `Sendable`, which anyone may hold.
	static func isReadBeforeActor(_ use: TypeBody.LevelUse, inClosureOf wrapperType: Property.PropertyType) -> Bool {
		!use.isOfLevelItself && !wrapperType.isSendable
	}

	private static let keyword = "sending"
}
