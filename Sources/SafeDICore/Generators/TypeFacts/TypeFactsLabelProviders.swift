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

/// Every form some type of a module declares (`@Instantiated`), forwards (`@Forwarded`) or aliases
/// (`@Received(fulfilledByDependencyNamed:)`), with the instance of each lazily instantiated one: the only values a receive
/// in a production root's world can read. A cycle's forwarded argument is a member's `@Forwarded`, and a field a seam's
/// fill binds is a declaration of the seam, which the module reaches. A receive of a label in no form these answer reads
/// `nil` wherever it is built, so it types no parameter of the functions that build it. Made once per module by its driver,
/// so the work grows with what the module's types declare, never with its roots (`GenerationWork.Step.collectingProvidersOfLabels`);
/// each receive asks it by lookup. The module's driver makes it before the production roots' worlds and hands it to each
/// through the module set's record store (`TypeFactsRecordFacts.ByRecord.labelProviders`), so it lives until the store
/// and the last production root's world built from it are released, at the end of the module's run.
struct TypeFactsLabelProviders: Sendable {
	init(of instantiables: [Instantiable]) {
		var forms = Set<Property>()
		var dependenciesRead = 0
		for instantiable in instantiables {
			// Each forwarded property with its by-value form (`Instantiable.forwardedReceivableProperties`), and each
			// declared or aliased one with its by-value form (`Dependency.receivableProperties`).
			for property in instantiable.forwardedReceivableProperties {
				forms.formUnion(CycleParameter.forms(providedBy: property))
			}
			for dependency in instantiable.dependencies {
				dependenciesRead += 1
				switch dependency.source {
				case .instantiated, .aliased:
					for property in dependency.receivableProperties {
						forms.formUnion(CycleParameter.forms(providedBy: property))
					}
				case .forwarded, .received:
					break
				}
			}
		}
		GenerationWork.record(dependenciesRead, by: .collectingProvidersOfLabels)
		self.forms = forms
	}

	/// Whether some form the module's types provide answers a receive of `property` (`ScopeGenerator.provides(_:aFormReadBy:)`).
	func answers(_ property: Property) -> Bool {
		property.formsReadByOnlyIfAvailableReceive.contains(where: forms.contains)
	}

	private let forms: Set<Property>
}
