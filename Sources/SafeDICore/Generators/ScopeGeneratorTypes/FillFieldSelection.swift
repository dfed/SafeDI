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

import Foundation
import SwiftParser
import SwiftSyntax

/// For a fill of a place whose case is nested by type, which of its fields (by index into `fillFields`) it takes
/// (`fillParameterFields`, `fillMemberParameterFields(takingPayloadFields:)`), decided once, when the fill's generator is
/// built: whether the generator it builds its type with reads a field, which these decide, never changes, and a level
/// function's member asks for them once per call it makes. It holds indices, not fields, and no generator, so it keeps
/// alive nothing the fill's generator does not.
final class FillFieldSelection: Sendable {
	init?(hole: SeamSignature.Hole, boundLabels: Set<String>, fields: [SeamSignature.Hole.Field], treeReads: FillTreeReadFacts) {
		guard let enumPlace = hole.enumPlace else { return nil }
		let carried = Set(enumPlace.values.map(\.property.label))
		var firstBoundIndexByLabel = [String: Int]()
		var parameterFieldIndices = [Int]()
		for (index, field) in fields.enumerated() where boundLabels.contains(field.property.label) {
			if firstBoundIndexByLabel[field.property.label] == nil {
				firstBoundIndexByLabel[field.property.label] = index
			}
			if !carried.contains(field.property.label), treeReads.reads(field.property) || treeReads.fieldsCarriedBySites.contains(field.property) {
				parameterFieldIndices.append(index)
			}
		}
		self.parameterFieldIndices = parameterFieldIndices
		// A payload value's field is the first bound field of its label, as a search of the bound fields in order finds it.
		payloadFieldIndices = enumPlace.values.compactMap { value in
			guard let index = firstBoundIndexByLabel[value.property.label],
			      treeReads.reads(value.property) || treeReads.fieldsCarriedBySites.contains(value.property)
			else { return nil }
			return index
		}
	}

	/// The bound fields not carried by the case's payload that the fill's tree reads or a site inside it carries.
	let parameterFieldIndices: [Int]
	/// For each value of the case's payload the fill's tree reads or a site inside it carries, the fill's bound field of
	/// its label.
	let payloadFieldIndices: [Int]
}
