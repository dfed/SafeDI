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

/// What node records refuse of a root's filled seam call so that they never lay out a root whose fills
/// `DependencyTreeGenerator.validateFills` reports: each fact a finding of it reads (`FillFinding.Kind`), judged from the
/// world and the holes alone, wider than the check, which judges the tree. A root refused here keeps its tree until the
/// check reads the facts.
enum FillFindingFacts {
	/// Whether a fill of `facts`, the fills of one call of `world`, reads anything `validateFills` judges: a label the
	/// place's path declares where the fill cannot read it (`uncarriedDeclarations`, `cycleReentryDeclarations`,
	/// `declarationsHiddenByFields`), a place whose fills build the seam again (`reenteringCallDeclarations`,
	/// `reenteringPlaceFields`), a field the root's module may not read, a field that does not give every form the fill's
	/// tree receives of its label, a lazy wrapper read beside a memo the fill binds of its label, or a label whose
	/// fields differ in form between the places of one case. Each place of a fill's case is judged (`FillFacts.caseHoles`):
	/// one emitted fill stands for every place of its case, and the check judges each place, whose path can bind what
	/// another's does not, as a place built in a `@Sendable` function beside one built in plain code.
	static func mayBeReported(_ facts: [FillFacts], in world: TypeFactsGraph) -> Bool {
		let rootModuleName = world.scope(of: world.rootDeclaration).instantiable.moduleName
		var fieldFormsByCaseAndLabel = [String: Set<TypeDescription>]()
		for fill in facts {
			let formsByLabel = receivedForms(beneath: fill.declaration, ofLabels: Set(fill.readLabels), in: world)
			for hole in fill.caseHoles where mayBeReported(fill, at: hole, formsByLabel: formsByLabel, rootModuleName: rootModuleName, fieldFormsByCaseAndLabel: &fieldFormsByCaseAndLabel) {
				return true
			}
		}
		return fieldFormsByCaseAndLabel.values.contains { $0.count > 1 }
	}

	/// Whether `fill` reads, at `hole`, one place of its case, anything `validateFills` judges there, recording the forms of
	/// the fields it reads in `fieldFormsByCaseAndLabel`.
	private static func mayBeReported(_ fill: FillFacts, at hole: SeamSignature.Hole, formsByLabel: [String: [(property: Property, isOnlyIfAvailable: Bool)]], rootModuleName: String?, fieldFormsByCaseAndLabel: inout [String: Set<TypeDescription>]) -> Bool {
		guard hole.reenteringCallDeclarations.isEmpty, hole.reenteringPlaceFields.isEmpty else { return true }
		// Inline, a receive only if available of the property the fill builds, or of its instance, finds it still being
		// built and is handed `nil`, as the fill's tree is, unless the property is an instantiator, which is handed a
		// wrapper of its own: the check judges nothing else of such a receive, so a label read only so is judged by none.
		let readLabels = Set(fill.readLabels).filter { label in
			guard let forms = formsByLabel[label] else { return true }
			return forms.contains { !$0.isOnlyIfAvailable || ScopeGenerator.isBuilder(hole.property) || !isOwnProperty($0.property, of: hole) }
		}
		let unreadableLabels = Set(hole.uncarriedDeclarations.map(\.property.label))
			.union(hole.cycleReentryDeclarations.map(\.property.label))
			.union(hole.declarationsHiddenByFields.map(\.property.label))
		guard readLabels.isDisjoint(with: unreadableLabels) else { return true }
		let caseKey = ScopeGenerator.fillCaseKey(of: hole)
		// A label the routes to the case's places declare in forms one value cannot carry.
		guard readLabels.isDisjoint(with: fill.irreconcilableLabels) else { return true }
		for field in hole.fields where readLabels.contains(field.property.label) {
			let label = field.property.label
			fieldFormsByCaseAndLabel["\(caseKey)\u{0}\(label)", default: []].insert(field.property.typeDescription.unwrapped)
			// A field is as visible as its type's proof (`TypeAccessProof`), and no field's type is `fileprivate` or `private`:
			// Swift rejects an initializer less private than a type it takes, and the macro rejects an `@Instantiable` type whose
			// initializer is `fileprivate` or `private` (`FixableInstantiableError.missingRequiredInitializer`), so every
			// type a declaration of the seam's tree takes is at least `internal`. Below `public`, only the seam's own module reads it.
			let isReadable = field.access >= .public || (rootModuleName != nil && rootModuleName == hole.scopeSeamModule.moduleName)
			guard isReadable else { return true }
			for form in formsByLabel[label, default: []] {
				// As `validateFills` asks whether a field gives a receive its value.
				let candidates = [form.property] + (form.property.typeDescription.isOptional ? [form.property.asUnwrappedProperty] : [])
				let provided = candidates.contains { $0 == field.property || $0 == field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding }
				guard provided else { return true }
				// A wrapper read beside a memo the fill binds of its label.
				guard form.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil || !fill.memoBoundLabels.contains(label) else { return true }
			}
		}
		return false
	}

	/// Whether `property`, which a type in a fill's tree receives, is `hole`'s own property or its instance, as
	/// `validateFills` asks (`findingsOfFill`).
	private static func isOwnProperty(_ property: Property, of hole: SeamSignature.Hole) -> Bool {
		[hole.property, hole.property.asLazilyInstantiatedInstanceProperty]
			.compactMap(\.self)
			.contains { $0 == property || $0 == property.asUnwrappedProperty }
	}

	/// The forms of each of `labels` the tree beneath `fill` receives, each with whether it is received only if available,
	/// in one walk of that tree.
	private static func receivedForms(beneath fill: DeclarationID, ofLabels labels: Set<String>, in world: TypeFactsGraph) -> [String: [(property: Property, isOnlyIfAvailable: Bool)]] {
		var forms = [String: [(property: Property, isOnlyIfAvailable: Bool)]]()
		var pending = [fill]
		var visited: Set = [fill]
		while let declaration = pending.popLast() {
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				switch dependency.source {
				case let .received(onlyIfAvailable):
					if labels.contains(dependency.property.label) {
						forms[dependency.property.label, default: []].append((dependency.property, onlyIfAvailable))
					}
				case let .aliased(fulfillingProperty, _, onlyIfAvailable):
					if labels.contains(fulfillingProperty.label) {
						forms[fulfillingProperty.label, default: []].append((fulfillingProperty, onlyIfAvailable))
					}
				case .instantiated, .forwarded:
					break
				}
			}
			for child in world.edges(from: declaration) where visited.insert(child).inserted {
				pending.append(child)
			}
		}
		return forms
	}
}
