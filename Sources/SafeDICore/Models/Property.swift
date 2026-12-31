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

import SwiftSyntax

/// A representation of a property.
/// e.g. `let myProperty: MyProperty`
public struct Property: Codable, Hashable, Comparable, Sendable {
	// MARK: Initialization

	public init(label: String, typeDescription: TypeDescription) {
		self.label = label
		self.typeDescription = typeDescription
		var hasher = Hasher()
		hasher.combine(label)
		hasher.combine(typeDescription)
		hashOfLabelAndTypeDescription = hasher.finalize()
	}

	// MARK: Decodable

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		try self.init(
			label: container.decode(String.self, forKey: .label),
			typeDescription: container.decode(TypeDescription.self, forKey: .typeDescription),
		)
	}

	// MARK: Public

	/// The label by which the property is referenced.
	public let label: String
	/// The type to which the property conforms.
	public let typeDescription: TypeDescription

	// MARK: Equatable

	public static func == (lhs: Property, rhs: Property) -> Bool {
		// Equal properties hash alike, so the hash each property computes once rejects nearly every unequal pair before the
		// type descriptions, whose comparison walks their trees, are compared.
		guard lhs.hashOfLabelAndTypeDescription == rhs.hashOfLabelAndTypeDescription else { return false }
		return lhs.label == rhs.label && lhs.typeDescription == rhs.typeDescription
	}

	// MARK: Hashable

	/// Feeds the hash of the label and type description, computed once when the property is created:
	/// sets and dictionaries of properties hash each property many times, and hashing a type
	/// description walks its whole tree.
	public func hash(into hasher: inout Hasher) {
		hasher.combine(hashOfLabelAndTypeDescription)
	}

	public func withUpdatedTypeDescription(_ typeDescription: TypeDescription) -> Self {
		.init(
			label: label,
			typeDescription: typeDescription,
		)
	}

	/// The property represented as source code.
	public var asSource: String {
		"\(label): \(typeDescription.asSource)"
	}

	/// The property as its declaration spells it, which a diagnostic prints.
	var asDeclaredSource: String {
		"\(label): \(typeDescription.asDeclared.asSource)"
	}

	// MARK: Comparable

	public static func < (lhs: Property, rhs: Property) -> Bool {
		if lhs.label != rhs.label {
			return lhs.label < rhs.label
		}
		return lhs.typeDescription.asSource < rhs.typeDescription.asSource
	}

	// MARK: Public

	public var asFunctionParamter: Property {
		.init(
			label: label,
			typeDescription: typeDescription.asFunctionParameter,
		)
	}

	public var asFunctionParamterSyntax: FunctionParameterSyntax {
		switch typeDescription {
		case .closure:
			FunctionParameterSyntax(
				firstName: .identifier(label),
				colon: .colonToken(trailingTrivia: .space),
				type: AttributedTypeSyntax(
					specifiers: [],
					attributes: AttributeListSyntax {
						AttributeSyntax(attributeName: IdentifierTypeSyntax(
							name: "escaping",
							trailingTrivia: .space,
						))
					},
					baseType: IdentifierTypeSyntax(name: .identifier(typeDescription.asSource)),
				),
			)
		case .attributed:
			FunctionParameterSyntax(
				firstName: .identifier(label),
				colon: .colonToken(trailingTrivia: .space),
				type: IdentifierTypeSyntax(name: .identifier(typeDescription.asFunctionParameter.asSource)),
			)
		case .simple,
		     .nested,
		     .composition,
		     .optional,
		     .implicitlyUnwrappedOptional,
		     .some,
		     .any,
		     .metatype,
		     .array,
		     .dictionary,
		     .hidden,
		     .tuple,
		     .unknown,
		     .variadic,
		     .void:
			FunctionParameterSyntax(
				firstName: .identifier(label),
				colon: .colonToken(trailingTrivia: .space),
				type: IdentifierTypeSyntax(name: .identifier(typeDescription.asSource)),
			)
		}
	}

	/// The parameter generated code declares for this property, `label: Type`, as `asFunctionParamterSyntax` spells it,
	/// but spelling a property of one of `typesDeclaredEscaping` `@escaping`
	/// (`TypeDescription.asFunctionParameter(amongTypesDeclaredEscaping:)`). Written as text, since emission declares one
	/// for every builder function.
	func functionParameterSource(amongTypesDeclaredEscaping typesDeclaredEscaping: Set<TypeDescription>) -> String {
		let type = if typesDeclaredEscaping.contains(typeDescription) {
			typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource
		} else {
			switch typeDescription {
			case .closure:
				"@escaping \(typeDescription.asSource)"
			case .attributed:
				typeDescription.asFunctionParameter.asSource
			case .simple,
			     .nested,
			     .composition,
			     .optional,
			     .implicitlyUnwrappedOptional,
			     .some,
			     .any,
			     .metatype,
			     .array,
			     .dictionary,
			     .hidden,
			     .tuple,
			     .unknown,
			     .variadic,
			     .void:
				typeDescription.asSource
			}
		}
		return "\(label): \(type)"
	}

	public func asPropertyAssignment(withTrailingNewline trailingNewline: Bool = false) -> CodeBlockItemSyntax {
		.init(
			item: .expr(ExprSyntax(InfixOperatorExprSyntax(
				leadingTrivia: .newline,
				leftOperand: MemberAccessExprSyntax(
					base: DeclReferenceExprSyntax(baseName: TokenSyntax.keyword(.`self`)),
					name: TokenSyntax.identifier(label),
				),
				operator: AssignmentExprSyntax(
					leadingTrivia: .space,
					trailingTrivia: .space,
				),
				rightOperand: DeclReferenceExprSyntax(
					baseName: TokenSyntax.identifier(label),
					trailingTrivia: trailingNewline ? .newline : nil,
				),
			))),
		)
	}

	// MARK: Internal

	/// The coding keys of the stored properties a `Property` encodes: not its hash, which Swift seeds
	/// differently in every process, so a hash written by one run would be wrong in the next.
	enum CodingKeys: String, CodingKey {
		case label
		case typeDescription
	}

	var asTupleElement: TupleTypeElementSyntax {
		TupleTypeElementSyntax(
			firstName: .identifier(label),
			colon: .colonToken(),
			type: IdentifierTypeSyntax(name: .identifier(typeDescription.asSource)),
		)
	}

	/// Whether this property precedes `other` where a mock lists the received dependencies it takes rather than
	/// builds – its flat `mock()` parameters and its `onlyIfAvailable` overrides: by label, then by kind of
	/// property – a constant, then an `Instantiator`, and so on in the order `PropertyType` lists the kinds,
	/// whether or not the property is optional – then as `<` orders them. A mock lists the forms of one dependency
	/// under one label, such as `x: X` and `x: Instantiator<X>`, in an order no type name decides.
	func precedesInMockOrder(_ other: Property) -> Bool {
		if label != other.label {
			label < other.label
		} else if propertyType != other.propertyType {
			PropertyType.allCases.first { $0 == propertyType || $0 == other.propertyType } == propertyType
		} else {
			self < other
		}
	}

	var propertyType: PropertyType {
		typeDescription.propertyType
	}

	var generics: [TypeDescription]? {
		typeDescription.simpleNameAndGenerics?.generics
	}

	/// The property with its type made optional. Every caller passes a property whose type is not optional: the forms a
	/// seam parameter provides are read from a non-optional parameter and from a wrapper's instance, which is never
	/// optional, and a received property that is optional already is kept as it is.
	var asOptionalProperty: Property {
		Property(label: label, typeDescription: .optional(typeDescription))
	}

	/// The property with its optional type unwrapped, or this property when its type is not optional. Most
	/// properties are not optional, and creating a property hashes its whole type description.
	var asUnwrappedProperty: Property {
		if case let .optional(unwrapped) = typeDescription {
			Property(label: label, typeDescription: unwrapped)
		} else {
			self
		}
	}

	/// The property with which a type receives the instance of an `@Instantiated` lazily instantiated dependency
	/// rather than its `LazilyInstantiated` wrapper: `service: LazilyInstantiated<Service>` is received by value
	/// as `service: Service`. The generated wrapper is never optional, so neither is this property.
	/// `nil` when the property is not lazily instantiated, and when the instance it creates is itself
	/// optional (`LazilyInstantiated<Service?>`): an instance that may be `nil` cannot be received by value.
	public var asLazilyInstantiatedInstanceProperty: Property? {
		guard let instanceType = typeDescription.unwrapped.lazilyInstantiatedInstanceType,
		      !instanceType.isOptional
		else { return nil }
		return Property(label: label, typeDescription: instanceType)
	}

	/// The by-value property a `@Forwarded` or aliased `LazilyInstantiated` property offers. Such a property is
	/// bound with exactly the type it declares, and the instance of an optional wrapper cannot be read
	/// unconditionally, so an optional property offers none.
	var asLazilyInstantiatedInstancePropertyOfDeclaredBinding: Property? {
		if typeDescription.isOptional {
			nil
		} else {
			asLazilyInstantiatedInstanceProperty
		}
	}

	/// The property as dependency cycle validation sees it: the constant a lazily instantiated property stands
	/// for, optional when the property is. A lazily instantiated dependency is created at most once, exactly
	/// like a constant, so it cannot break a dependency cycle: a tree is valid with a lazily instantiated
	/// property if and only if it is valid with that constant.
	var asValidatedForDependencyCycles: Property {
		if let instanceType = typeDescription.lazilyInstantiatedInstanceType {
			Property(label: label, typeDescription: instanceType)
		} else {
			self
		}
	}

	/// The forms in which a property a mock's tree receives, as dependency cycle validation sees it, is on the mock's
	/// instantiation stack while it is being built: as itself, unwrapped, and as the optional form of that. A mock
	/// promotes a received optional property as the non-optional value it builds, and its generated code passes an
	/// `onlyIfAvailable` receive of either form `nil` inside the tree that builds the other.
	var formsOnMockInstantiationStack: [Property] {
		let unwrappedProperty = asUnwrappedProperty
		return [self, unwrappedProperty, Property(label: unwrappedProperty.label, typeDescription: .optional(unwrappedProperty.typeDescription))]
	}

	// MARK: PropertyType

	public enum PropertyType: CaseIterable, Sendable {
		/// A `let` property.
		case constant
		/// An `Instantiator` property.
		/// The instantiated product is not forwarded down the dependency tree. This is done intentionally to avoid unexpected retains.
		case instantiator
		/// An `ErasedInstantiator` property.
		/// The instantiated product is not forwarded down the dependency tree. This is done intentionally to avoid unexpected retains.
		case erasedInstantiator
		/// A `SendableInstantiator` property.
		/// The instantiated product is not forwarded down the dependency tree. This is done intentionally to avoid unexpected retains.
		case sendableInstantiator
		/// A `SendableErasedInstantiator` property.
		/// The instantiated product is not forwarded down the dependency tree. This is done intentionally to avoid unexpected retains.
		case sendableErasedInstantiator
		/// A `LazilyInstantiated` property.
		/// The instance is created once, the first time it is requested. Types further down the dependency tree can receive the instance itself.
		case lazilyInstantiated
		/// A `SendableLazilyInstantiated` property.
		/// The instance is created once, the first time it is requested. Types further down the dependency tree can receive the instance itself.
		case sendableLazilyInstantiated

		/// The name of the SafeDI type that wraps a property of this kind, which generated code constructs by that
		/// name, or `nil` for a constant. `TypeDescription.propertyType` recognizes a property's kind by this name.
		public var wrapperTypeName: String? {
			switch self {
			case .constant:
				nil
			case .instantiator:
				Dependency.instantiatorType
			case .erasedInstantiator:
				Dependency.erasedInstantiatorType
			case .sendableInstantiator:
				Dependency.sendableInstantiatorType
			case .sendableErasedInstantiator:
				Dependency.sendableErasedInstantiatorType
			case .lazilyInstantiated:
				Dependency.lazilyInstantiatedType
			case .sendableLazilyInstantiated:
				Dependency.sendableLazilyInstantiatedType
			}
		}

		public var isConstant: Bool {
			switch self {
			case .constant:
				true
			case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated:
				false
			}
		}

		public var isInstantiator: Bool {
			switch self {
			case .instantiator, .sendableInstantiator:
				true
			case .constant, .erasedInstantiator, .sendableErasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated:
				false
			}
		}

		public var isErasedInstantiator: Bool {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				true
			case .constant, .instantiator, .sendableInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated:
				false
			}
		}

		public var isLazilyInstantiated: Bool {
			switch self {
			case .lazilyInstantiated, .sendableLazilyInstantiated:
				true
			case .constant, .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
				false
			}
		}

		/// Whether the wrapper is one of the four instantiators, erased or not, which build a value each time they are asked.
		var isAnyInstantiator: Bool {
			switch self {
			case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
				true
			case .constant, .lazilyInstantiated, .sendableLazilyInstantiated:
				false
			}
		}

		public var isSendable: Bool {
			switch self {
			case .instantiator, .erasedInstantiator, .constant, .lazilyInstantiated:
				false
			case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazilyInstantiated:
				true
			}
		}
	}

	// MARK: Private

	/// The hash of `label` and `typeDescription`, computed once by the initializer every
	/// property is created through. Not encoded, and not compared by `==`.
	private let hashOfLabelAndTypeDescription: Int
}

extension Collection<Property> {
	/// The properties in `Property` order, each spelled as `asSource`, joined by commas: each property's type is spelled
	/// once, where sorting by `<` spells both types of every comparison.
	var spelledInOrder: String {
		if count == 1, let property = first {
			property.asSource
		} else {
			map { (label: $0.label, type: $0.typeDescription.asSource) }
				.sorted { ($0.label, $0.type) < ($1.label, $1.type) }
				.map { "\($0.label): \($0.type)" }
				.joined(separator: ", ")
		}
	}
}
