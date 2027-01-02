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

/// The path to each place of a called library as the types on the way declare it, which orders places, builders and cases of
/// levels without reading a name.
struct LibraryPlacePaths {
	/// Where each type on the way to `hole` declares the next among its dependencies, from the library's type to the place.
	mutating func pathAsDeclared(to hole: SeamSignature.Hole, instantiables: [TypeDescription: Instantiable]) -> [Int] {
		// Two libraries may each keep a type of one name on the way, and one deeper down a type of the called type's name, so
		// the types are matched in their order, the called type, which declares the first step and has one name in every
		// module, before them.
		let way = hole.wayOrderingPlaces
		var typesAhead = way.typesToOwner[...]
		return (way.passedUpRoute + way.declaredSitePath).enumerated().map { offset, declared -> Int in
			guard let declaringType = declared.declaringType else { return 0 }
			guard offset > 0, let index = typesAhead.firstIndex(where: { $0.type == declaringType }) else {
				return positionAsDeclared(declared.property, by: SeamSignature.Hole.PathType(type: declaringType, moduleName: nil), instantiables: instantiables)
			}
			typesAhead = typesAhead[index...]
			return positionAsDeclared(declared.property, by: typesAhead[index], instantiables: instantiables)
		}
	}

	/// Where `type` declares `property` among its dependencies: a location says so only in the type's own module.
	private mutating func positionAsDeclared(_ property: Property, by type: SeamSignature.Hole.PathType, instantiables: [TypeDescription: Instantiable]) -> Int {
		if let positions = positionsByLabelAndType[type] {
			return positions[property.label] ?? positions.count
		} else {
			let positions = Dictionary((instantiables.declaration(of: type)?.dependencies ?? []).enumerated().map { ($1.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			positionsByLabelAndType.setValue(positions, for: type)
			return positions[property.label] ?? positions.count
		}
	}

	/// The position of each dependency of a library's type among the type's own, by label, of the types on the way to a place.
	private var positionsByLabelAndType = TableByKey<SeamSignature.Hole.PathType, [String: Int]>()
}
