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

/// How a mock builds one type: the initializer or hand-written mock it calls and the values worked out from it,
/// which do not depend on the property a node builds. Every node of a type built the same way within one mock root's
/// tree shares one (`MockConstructions`), so a tree with a node per path holds these once per type, not once per
/// node.
final class MockConstruction: Sendable {
	/// The declaration the construction was worked out from, which a node that shares it must equal.
	let instantiable: Instantiable
	/// Whether a compatible user-defined mock method exists for this type.
	let useMockInitializer: Bool
	/// `PublicMockCall.typesDeclaredEscaping` of the node's call, which `builderParameterTypes` reads.
	let builderTypesDeclaredEscaping: Set<TypeDescription>
	let isExtensionBased: Bool
	let defaultParameters: [DefaultParameter]
	let constructionAttributes: String?
	let dependencies: [Dependency]
	let constructionReturnType: TypeDescription
	let customMockName: String?
	let concreteType: TypeDescription
	let sourceFilePath: String?
	let mockDeclarationLocation: Dependency.DeclarationLocation?
	let forwardedProperties: Set<Property>
	/// The labels of `dependencies`.
	let dependencyInnerLabels: Set<String>
	/// Construction arguments surfaced at the mock call site, with elided non-dependency defaults removed (`Self.isElidedInCallSite`).
	let callSiteArguments: [Initializer.Argument]
	/// The parameter types of the builder closures that override how a node is built, one per call-site argument.
	let builderParameterTypes: [TypeDescription]

	init(
		instantiable: Instantiable,
		useMockInitializer: Bool,
		builderTypesDeclaredEscaping: Set<TypeDescription>,
	) {
		self.instantiable = instantiable
		self.useMockInitializer = useMockInitializer
		self.builderTypesDeclaredEscaping = builderTypesDeclaredEscaping
		let constructionInitializer: Initializer? = if useMockInitializer, let mockInitializer = instantiable.mockInitializer {
			mockInitializer
		} else {
			instantiable.initializer
		}
		let constructionArguments = constructionInitializer?.arguments ?? []
		defaultParameters = constructionInitializer.map { constructionInitializer in
			DefaultParameter.defaultParameters(
				of: constructionInitializer,
				dependencies: instantiable.dependencies,
			)
		} ?? []
		constructionAttributes = constructionInitializer?.spelledAttributes
		isExtensionBased = instantiable.declarationType.isExtension
		dependencies = instantiable.dependencies
		constructionReturnType = (useMockInitializer ? instantiable.mockCallReturnType : nil) ?? instantiable.concreteInstantiable
		customMockName = instantiable.customMockName
		concreteType = instantiable.concreteInstantiable
		sourceFilePath = instantiable.sourceFilePath
		mockDeclarationLocation = instantiable.mockDeclarationLocation
		// Collect forwarded properties for Instantiator edges.
		forwardedProperties = Set(
			instantiable.dependencies
				.filter { $0.source == .forwarded }
				.map(\.property),
		)
		let dependencyInnerLabels = Set(instantiable.dependencies.map(\.property.label))
		self.dependencyInnerLabels = dependencyInnerLabels
		let callSiteArguments = constructionArguments.filter { argument in
			!ScopeGenerator.isElidedInCallSite(argument, dependencyInnerLabels: dependencyInnerLabels)
		}
		self.callSiteArguments = callSiteArguments
		// The override closure of a call of another module's public mock passes what it is handed on to that `mock()`, so
		// a function spelled as a name, such as an erased instantiator's `Builder`, is handed `@escaping` where the called
		// mock takes it so (`PublicMockCall.typesDeclaredEscaping`).
		// A deliberate gap beside `MockedTypeSpellings`, which spells what the mock root binds as the mocked type does, or
		// as the most explicit of the tree's receivers does: the closure takes each argument as the initializer declares
		// it, so a protocol the type spells without `any`, which the mocked type or another receiver spells with it, warns
		// here in a module that enables the `ExistentialAny` upcoming feature. The argument reads whichever declaration of
		// its label is nearest above the node, which a type between the node and the mock root can declare in a spelling of
		// its own, and which the node is not told. The bindings of the arguments in the type's builder function share the
		// gap (`emitReceiverBindings`).
		builderParameterTypes = callSiteArguments.map { argument in
			(argument.typeDescription.strippingEscaping.autoclosureValueType ?? argument.typeDescription).asFunctionParameter(amongTypesDeclaredEscaping: builderTypesDeclaredEscaping)
		}
	}
}
