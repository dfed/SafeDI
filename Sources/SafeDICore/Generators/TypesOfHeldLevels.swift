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

/// The types of levels that hold others at their places, each made once. A level's type is generic over that of the level
/// its places hold, which most often is the type of another level too. A chain of libraries makes a level for each way
/// through its places, so types that don't share those within them would take memory for every level on every way.
struct TypesOfHeldLevels: Sendable {
	/// The type of the level of `keys`, the outermost first, whose innermost places build `builtType`.
	/// - Parameter typeOfEnum: How the enum of a key is spelled, or `nil` for a key whose level the type leaves out. It has to
	///   say the same of a key each time.
	mutating func type(of keys: ArraySlice<SeamSignature.ScopeEnum.Key>, building builtType: TypeDescription, typeOfEnum: (SeamSignature.ScopeEnum.Key) -> TypeDescription?) -> TypeDescription {
		// The longest end of the keys whose type is known already.
		var typeByKeys = typeByKeysByBuiltType.removeValue(forKey: builtType) ?? [:]
		var firstKnown = keys.startIndex
		var type = builtType
		while firstKnown < keys.endIndex {
			if let known = typeByKeys[keys[firstKnown...]] {
				type = known
				break
			} else {
				firstKnown += 1
			}
		}
		for index in (keys.startIndex..<firstKnown).reversed() {
			let enumType = typeByEnumKey[keys[index]] ?? typeOfEnum(keys[index])
			typeByEnumKey[keys[index]] = enumType
			type = enumType.map { ReservedName.levelType(ofEnum: $0, built: type) } ?? type
			typeByKeys[keys[index...]] = type
		}
		typeByKeysByBuiltType[builtType] = typeByKeys
		return type
	}

	private var typeByKeysByBuiltType = [TypeDescription: [ArraySlice<SeamSignature.ScopeEnum.Key>: TypeDescription]]()
	private var typeByEnumKey = [SeamSignature.ScopeEnum.Key: TypeDescription]()
}
