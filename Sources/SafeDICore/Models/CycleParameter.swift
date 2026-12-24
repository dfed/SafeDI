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

/// A parameter of the builder function of a scope that a lazy cycle closes on: a label the function's body receives
/// from the scopes enclosing it that a scope between it and one of its cycle-closing scopes declares again.
///
/// A cycle-closing scope builds nothing: it refers to the builder function of the enclosing scope with its property
/// (see `ScopeGenerator`'s `isPropertyCycle`). That function would capture the declarations in scope where it is
/// declared, above the cycle, while the type a cycle-closing scope builds receives each label from the nearest
/// declaration on its own path, as every other `@Received` property does. So the function takes such a label as a
/// parameter, the scope that declares the function passes the binding in scope there, and each cycle-closing scope
/// passes its own nearest declaration: the property, its instance, or `nil` where it is unavailable.
enum CycleParameter {
	/// A receive of a parameter's label in the function's body.
	struct Receiver: Hashable, Sendable {
		/// The property received: the fulfilling property for an aliased dependency, the declared property otherwise.
		let property: Property
		/// Where the receiving dependency is declared.
		let declarationLocation: Dependency.DeclarationLocation?
		/// The types from the type the function builds to the receiving type, both included.
		let chain: [TypeDescription]
	}

	/// The forms a parameter of `property` provides to a function's body that receives `receivedForms` of its label: those
	/// a declaration of `property` provides, and, for an optional one, the non-optional form it is made from where the
	/// body receives it.
	private static func forms(providedBy property: Property, receivedForms: Set<Property>) -> Set<Property> {
		var providedForms = forms(providedBy: property)
		if case let .optional(unwrapped) = property.typeDescription, receivedForms.contains(Property(label: property.label, typeDescription: unwrapped)) {
			providedForms.insert(property.asUnwrappedProperty)
		}
		return providedForms
	}

	/// `forms(providedBy: property).spelledInOrder`, spelled without hashing a form: the forms share `property`'s label, so
	/// their order is that of their types' source texts.
	static func spelledForms(providedBy property: Property) -> String {
		var forms = [property]
		if !property.typeDescription.isOptional {
			forms.append(property.asOptionalProperty)
		}
		if let instanceProperty = property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
			for form in [instanceProperty, instanceProperty.asOptionalProperty] where !forms.contains(form) {
				forms.append(form)
			}
		}
		guard forms.count > 1 else { return property.asSource }
		return forms.map(\.typeDescription.asSource)
			.sorted()
			.map { "\(property.label): \($0)" }
			.joined(separator: ", ")
	}

	/// The forms a declaration of `property` provides to the scopes beneath it.
	static func forms(providedBy property: Property) -> Set<Property> {
		// Room for the most forms a property provides: a set that grew to them would allocate again.
		var forms = Set<Property>(minimumCapacity: 4)
		forms.insert(property)
		if !property.typeDescription.isOptional {
			forms.insert(property.asOptionalProperty)
		}
		if let instanceProperty = property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
			forms.insert(instanceProperty)
			forms.insert(instanceProperty.asOptionalProperty)
		}
		return forms
	}

	/// The property one parameter takes to pass `forms`, the forms of one label a function's body receives from the
	/// scopes enclosing it, of which some receiver requires `requiredForms`, with the forms it passes; or `nil` where no
	/// one parameter can pass them. It reads the forms alone,
	/// so the per-type facts type a function's parameter by it too (`TypeFactsWorld.parameterType(of:_:)`).
	static func property(passing forms: Set<Property>, requiredForms: Set<Property>) -> (property: Property, passedForms: Set<Property>)? {
		// The forms the parameter must provide: those a receiver requires, or every form where none is required.
		let formsToProvide = requiredForms.isEmpty ? forms : requiredForms
		// A parameter no receiver requires is made optional, since a scope that calls the function may then have nothing
		// to pass.
		let property = formsToProvide.sorted()
			.first { formsToProvide.isSubset(of: Self.forms(providedBy: $0)) }
			.map { requiredForms.isEmpty && !$0.typeDescription.isOptional ? $0.asOptionalProperty : $0 }
		let passedForms = property.map { forms.intersection(Self.forms(providedBy: $0, receivedForms: forms)) } ?? []
		let unpassedForms = forms.subtracting(passedForms)
		let passesEveryFormACallCanProvide = if requiredForms.isEmpty {
			// An optional wrapper offers no instance, so a parameter made optional can provide fewer forms than the form
			// it was made from.
			unpassedForms.isEmpty
		} else {
			// A form is passed `nil` only where no declaration that provides the required forms could provide it too.
			!unpassedForms.contains { requiredForms.isSubset(of: Self.forms(providedBy: $0.asUnwrappedProperty)) }
		}
		guard let property, passesEveryFormACallCanProvide else { return nil }
		return (property, passedForms)
	}
}

extension CycleParameter {
	/// A declaration of a label between the scope a lazy cycle closes on and one of its cycle-closing scopes, which the
	/// tree that cycle-closing scope builds again reads in place of the declarations above the function it closes on.
	struct Redeclaration: Hashable, Sendable {
		/// The declared property.
		let property: Property
		/// The type that declares it.
		let declaringType: TypeDescription
		/// Where it is declared, or `nil` for a declaration no `@Instantiable` type spells.
		let declarationLocation: Dependency.DeclarationLocation?

		/// The one of `self` and `other` that comes first in source order, then in property order, so that which of several
		/// declarations a diagnostic notes never depends on the order a walk met them in.
		func preceding(_ other: Redeclaration) -> Redeclaration {
			if declarationLocation == other.declarationLocation {
				(other.property, other.declaringType) < (property, declaringType) ? other : self
			} else {
				Dependency.DeclarationLocation.precedesInSourceOrder(declarationLocation, other.declarationLocation) ? self : other
			}
		}
	}
}

/// A label the body of the builder function a lazy cycle closes on receives from the scopes enclosing the function, which
/// a scope between the function and one of its cycle-closing scopes declares again, in forms no one parameter can pass:
/// a form a receiver requires beside one the parameter cannot carry that a declaration providing it could provide too,
/// or, where no receiver requires one, forms no one parameter provides together (see `CycleParameter.property(passing:requiredForms:)`). The
/// type a cycle-closing scope builds again would read the label from above the function instead of from its nearest
/// declaration, so SafeDITool reports it.
struct UnpassableCycleLabel: Hashable, Sendable {
	/// The type the function builds.
	let builtType: TypeDescription
	/// The first receive of the label in the function's body.
	let receiver: CycleParameter.Receiver
	/// The forms of the label the function's body receives, in property order.
	let forms: [Property]
	/// The declaration of the label between the function and one of its cycle-closing scopes.
	let redeclaration: CycleParameter.Redeclaration
}
