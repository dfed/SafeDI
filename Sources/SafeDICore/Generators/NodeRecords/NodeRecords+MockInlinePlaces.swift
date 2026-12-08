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

/// A place of another module's public mock that a mock root's world builds inline reads the builder `mock()` takes for the
/// places of its hole type and family that the root's calls fill, where no override of its own is set, as a call of the
/// public mock hands the place the builder (`PlaceRecord.requiresAbsent`), whatever label the place has
/// (`MockLowering.inlinePlaceBuilders(in:builders:foreignPublicMocks:)`).
extension NodeRecords {
	/// `record`, the record of a constant `mock()` builds as `declaration`, reading first the builder `mock()` takes for it
	/// where it is a place of another module's public mock built inline (`MockLowering.inlinePlaceBuilders(in:builders:foreignPublicMocks:)`),
	/// used where the place's own override, the closure the record tries first, is not set.
	static func readingInlinePlaceBuilder(_ record: BuiltPlaceRecord, of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> BuiltPlaceRecord {
		guard let builder = world.rootLevelNames.inlinePlaceBuilders[declaration] else { return record }
		var record = record
		// The builder returns the place's type, as an erased node's override does, so the place's function returns that
		// type too, its construction erased to it (`mockErasedDecoration(of:)`): a node a fill's tree builds by its
		// initializer has no override to decorate it.
		if record.hasFunction {
			record.returnsPropertyType = true
		}
		let override = record.alternatives.last { $0.bindingName == ReservedName.configurationBuilderPropertyName }
		record.alternatives.insert(ConstructionAlternative(
			closure: .spliced([.text(builder.name)]),
			bindingName: builder.isOptional ? builder.name : nil,
			requiresAbsent: override.map { [$0.closure] } ?? [],
			// A wrapper's function is handed the value its wrapper forwards, which the builder takes alone: the construction's
			// argument of the forwarded label, beside any value the construction receives.
			use: record.forwardedProperties.isEmpty ? .calledWithNoArguments : .calledWithArguments(at: record.arguments.indices.filter { position in
				record.forwardedProperties.contains { $0.label == record.arguments[position].label }
			}),
			resultWrapper: nil,
		), at: 0)
		return record
	}
}
