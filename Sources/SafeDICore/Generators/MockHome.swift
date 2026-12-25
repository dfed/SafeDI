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
/// 3. The call is not inside a `@Sendable` function: a home on the main actor cannot be called from one.
/// 4. The module run writes B's own `mock()`, the witness that B's extension, with B's attributes, builds everything
///    beneath B as this module sees it. A type another module mocks has no home here.
///
/// The claim the conditions carry: wherever building B inline compiles in the caller, calling B's home compiles.
enum MockHome {
	/// Why a mocked type has no home (condition 1), or `nil` where it has one.
	enum TypeRefusal: String, Sendable {
		case constructionSpelledNonisolated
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

	// MARK: Private

	private static let nonisolatedModifier = "nonisolated"

}

