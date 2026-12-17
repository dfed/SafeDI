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

extension NodeRecords {
	/// The by-value properties `declaration`'s type receives, in `variant`, as the instance of a `LazilyInstantiated` or a
	/// `SendableLazilyInstantiated` declared above it: what the tree hands its place as `lazilyInstantiatedInstanceProperties`
	/// (`Scope.createScopeGenerator`), read from the variant's key alone, which every call of the variant shares.
	///
	/// A required receive's read (`value`) keys in full, so its key names the declaration that answers it, whose instance it
	/// reads where that declaration is a lazy wrapper. A receive only if available keys by rule 1, which names only the
	/// wrapper kind of a wrapper answering a read of its value (`TypeFactsGraph.optionalParameterKey(of:)`): the instance is
	/// then the receive's own unwrapped property, the value it reads.
	static func lazilyInstantiatedInstanceProperties(of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts) -> Set<Property> {
		// Most places receive nothing, and this is read for every variant, so a type that receives nothing reads no key.
		let dependencies = world.scope(of: declaration).instantiable.dependencies
		guard dependencies.contains(where: \.source.isReceived) else { return [] }
		let reads = world.reads(of: declaration)
		let keys = world.keys(of: variant)
		// A later read of one label and channel answers for both, so the last read's key stands.
		var valueKeyByLabel = [String: AnswerID]()
		// A production world's receive only if available is read per form of its label (`Read.form`).
		var optionalValueKeyByLabel = [String: AnswerID]()
		var optionalValueKeyByForm = [Property: AnswerID]()
		for (read, key) in zip(reads.lazy.map(world.read), keys) {
			switch read.channel {
			case .value:
				valueKeyByLabel[world.text(ofLabel: read.label)] = key
			case .optionalValue:
				if let form = world.formProperty(read.form) {
					optionalValueKeyByForm[form] = key
				} else {
					optionalValueKeyByLabel[world.text(ofLabel: read.label)] = key
				}
			case .optional, .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
				break
			}
		}
		var properties = Set<Property>()
		for dependency in dependencies {
			switch dependency.source {
			case .received(onlyIfAvailable: true):
				// A receive of the wrapper itself is handed the wrapper, never its instance.
				if let key = optionalValueKeyByForm[dependency.property.asUnwrappedProperty] ?? optionalValueKeyByLabel[dependency.property.label], isLazyWrapperOfAValueRead(key), dependency.property.asUnwrappedProperty.propertyType.isConstant {
					properties.insert(dependency.property.asUnwrappedProperty)
				}
			case .received(onlyIfAvailable: false):
				if let key = valueKeyByLabel[dependency.property.label], let declared = world.declaredProperty(ofKey: key), !declared.typeDescription.isOptional, let instance = declared.asLazilyInstantiatedInstanceProperty {
					properties.insert(instance)
				}
			case .instantiated, .forwarded, .aliased:
				// An alias is a leaf of its own, whose record reads its key (`renameRecord`).
				break
			}
		}
		return properties
	}

	/// The `LazilyInstantiated` or `SendableLazilyInstantiated` declared above `declaration` that answers, in `variant`, its
	/// type's receive of `label` by value, spelled with that label, or `nil` where a by-value declaration answers it: the
	/// declaration a fill beneath the type captures of the label, as the type binds nothing of its own and reads the
	/// wrapper's instance (`lazilyInstantiatedInstanceProperties(of:variant:in:)`).
	static func lazilyInstantiatedWrapper(answeringReceiveOf label: String, of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts) -> Property? {
		// A later read of one label and channel answers for both, so the last read's key stands.
		var valueKey: AnswerID?
		for (read, key) in zip(world.reads(of: declaration).lazy.map(world.read), world.keys(of: variant)) where read.channel == .value && world.text(ofLabel: read.label) == label {
			valueKey = key
		}
		guard let valueKey, let declared = world.declaredProperty(ofKey: valueKey), !declared.typeDescription.isOptional, declared.asLazilyInstantiatedInstanceProperty != nil else { return nil }
		return Property(label: label, typeDescription: declared.typeDescription)
	}

	/// Whether `declaration`'s type receives `label` only if available by value and, in `variant`, a `LazilyInstantiated` or a
	/// `SendableLazilyInstantiated` above it answers that read: the type binds nothing of its own, and reads the wrapper's
	/// instance (`lazilyInstantiatedInstanceProperties(of:variant:in:)`), so a fill beneath it reads the wrapper above.
	static func readsLazilyInstantiatedInstanceOnlyIfAvailable(_ label: String, of declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts) -> Bool {
		let receives = world.scope(of: declaration).instantiable.dependencies.filter { dependency in
			dependency.source == .received(onlyIfAvailable: true) && dependency.property.label == label && dependency.property.asUnwrappedProperty.propertyType.isConstant
		}
		guard !receives.isEmpty else { return false }
		// A later read of one label, channel and form answers for both, so the last read's key stands.
		var optionalValueKey: AnswerID?
		for (read, key) in zip(world.reads(of: declaration).lazy.map(world.read), world.keys(of: variant)) where read.channel == .optionalValue && world.text(ofLabel: read.label) == label {
			guard world.formProperty(read.form).map({ form in receives.contains { $0.property.asUnwrappedProperty == form } }) ?? true else { continue }
			optionalValueKey = key
		}
		return optionalValueKey.map(isLazyWrapperOfAValueRead) ?? false
	}

	/// Whether `key`, a read's key that rule 1 projected, is a lazy wrapper answering a read of its value.
	static func isLazyWrapperOfAValueRead(_ key: AnswerID) -> Bool {
		key == TypeFactsGraph.optionalLazilyInstantiatedParameterKey || key == TypeFactsGraph.optionalSendableLazilyInstantiatedParameterKey
	}
}
