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

import Testing
@testable import SafeDICore

struct TypesOfHeldLevelsTests {
	/// Six libraries in a chain that each have two places, one filled before the other: 64 ways lead through them. A way's
	/// type names all six levels on it, and each level's own type is spelled once, not once per way.
	@Test
	func type_spellsEachEnumOnce_whenManyWaysHoldTheSameLevels() {
		let keysByLibrary = (0..<6).map { library in (0..<2).map { Self.key(library: library, place: $0) } }
		let ways = keysByLibrary.reduce([[]]) { ways, keys in ways.flatMap { way in keys.map { way + [$0] } } }
		var typesOfHeldLevels = TypesOfHeldLevels()
		var spelledKeys = [SeamSignature.ScopeEnum.Key]()
		for way in ways {
			let type = typesOfHeldLevels.type(of: way[...], building: Self.window) { key in
				spelledKeys.append(key)
				return Self.enumType(of: key)
			}
			#expect(type == way.reversed().reduce(Self.window) { ReservedName.levelType(ofEnum: Self.enumType(of: $1), built: $0) })
		}
		#expect(ways.count == 64)
		#expect(spelledKeys.count == 12)
	}

	@Test
	func type_leavesOutLevel_whenItsEnumHasNoSpelling() {
		let (outer, inner) = (Self.key(library: 0, place: 0), Self.key(library: 1, place: 0))
		var typesOfHeldLevels = TypesOfHeldLevels()
		let type = typesOfHeldLevels.type(of: [outer, inner], building: Self.window) { $0 == inner ? nil : Self.enumType(of: $0) }
		#expect(type == ReservedName.levelType(ofEnum: Self.enumType(of: outer), built: Self.window))
	}

	@Test
	func type_namesWhatThePlaceBuilds_whenTheSameLevelsHoldPlacesOfTwoTypes() {
		let key = Self.key(library: 0, place: 0)
		let door: TypeDescription = .simple(name: "Door", generics: [])
		var typesOfHeldLevels = TypesOfHeldLevels()
		let types = [Self.window, door].map { typesOfHeldLevels.type(of: [key], building: $0, typeOfEnum: Self.enumType(of:)) }
		#expect(types == [Self.window, door].map { ReservedName.levelType(ofEnum: Self.enumType(of: key), built: $0) })
	}

	private static let window: TypeDescription = .simple(name: "Window", generics: [])

	private static func key(library: Int, place: Int) -> SeamSignature.ScopeEnum.Key {
		let type: TypeDescription = .simple(name: "Place\(place)", generics: [])
		return SeamSignature.ScopeEnum.Key(seamType: .simple(name: "Library\(library)", generics: []), holeType: SeamSignature.HoleType(instantiatedType: type, builtType: type), isSendable: false)
	}

	private static func enumType(of key: SeamSignature.ScopeEnum.Key) -> TypeDescription {
		.nested(name: "SafeDIScope_\(key.holeType.builtType.asSource)", parentType: key.seamType, generics: [])
	}
}
