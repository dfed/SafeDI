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
	/// in the family of `variant`'s body, used where the place's own override, the closure the record tries first, is not set.
	static func readingInlinePlaceBuilder(_ record: BuiltPlaceRecord, of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts) -> BuiltPlaceRecord {
		guard let builder = world.rootLevelNames.inlinePlaceBuilders[declaration] ?? world.rootLevelNames.inlinePlaceBuildersByVariant[variant] else { return record }
		var record = record
		// The builder returns the place's type, as an erased node's override does, so the place's function returns that
		// type too, its construction erased to it (`mockErasedDecoration(of:)`): a node a fill's tree builds by its
		// initializer has no override to decorate it.
		if record.hasFunction {
			record.returnsPropertyType = true
		}
		let override = record.alternatives.last { $0.bindingName == ReservedName.configurationBuilderPropertyName }
		var alternative = ConstructionAlternative(
			closure: .spliced([.text(builder.name)]),
			bindingName: builder.isOptional ? builder.name : nil,
			requiresAbsent: override.map { [$0.closure] } ?? [],
			use: builderUse(of: record, takesForwardedValue: builder.takesForwardedValue),
			resultWrapper: nil,
		)
		// A wrapper's builder is called with what the wrapper forwards alone, so the place builds no child where it answers,
		// as 2.4.5 decides at the wrapper. 2.4.5 builds a constant's children before it reads the builder, and so does its
		// function here.
		alternative.answersBeforeBody = !record.property.propertyType.isConstant
		record.alternatives.insert(alternative, at: 0)
		return record
	}

	/// How the place `record` builds calls the builder `mock()` takes for it. A wrapper's function is handed the values its
	/// wrapper forwards, which the builder takes alone, as its `ForwardedProperties`: the construction's argument of the
	/// one forwarded label, or a tuple of the arguments of every forwarded label, in the sorted order of the tuple the
	/// `@Instantiable` macro spells as `ForwardedProperties` (`asForwardedPropertiesTypeDescription`), beside any value the
	/// construction receives. An instantiator's `Builder` (`takesForwardedValue`) of a place that forwards nothing takes
	/// `Void`, which a call with no argument does not pass, so it is called with `()`.
	private static func builderUse(of record: BuiltPlaceRecord, takesForwardedValue: Bool) -> ConstructionAlternative.Use {
		let positions = record.forwardedProperties.sorted().compactMap { forwarded in
			record.arguments.indices.first { record.arguments[$0].label == forwarded.label }
		}
		switch positions.count {
		case 0:
			return takesForwardedValue ? .calledWithTupleOfArguments(at: []) : .calledWithNoArguments
		case 1:
			return .calledWithArguments(at: positions)
		default:
			return .calledWithTupleOfArguments(at: positions)
		}
	}
}
