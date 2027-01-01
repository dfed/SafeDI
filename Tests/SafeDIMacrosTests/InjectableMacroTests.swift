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

import SwiftSyntaxMacros
import SwiftSyntaxMacrosGenericTestSupport
import Testing

#if canImport(SafeDIMacros)
	@testable import SafeDIMacros

	let injectableTestMacros: [String: Macro.Type] = [
		Dependency.Source.instantiatedRawValue: InjectableMacro.self,
		Dependency.Source.receivedRawValue: InjectableMacro.self,
		Dependency.Source.forwardedRawValue: InjectableMacro.self,
	]

	struct InjectableMacroTests {
		// MARK: Behavior Tests

		@Test
		func providingMacros_containsInjectable() {
			#expect(SafeDIMacroPlugin().providingMacros.contains(where: { $0 == InjectableMacro.self }))
		}

		@Test
		func propertyIsFulfilledByTypeWithStringLiteral_expandsWithoutIssue() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "SomethingElse") let something: Something
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let something: Something
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func propertyIsFulfilledByTypeWithStringLiteralNestedType_expandsWithoutIssue() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @Instantiated(fulfilledByType: "Module.ConcreteType") let instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    let instantiatedA: InstantiatedA
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenReceivedPropertyIsErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received let childBuilder: ErasedInstantiator<String, AnyChild>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let childBuilder: ErasedInstantiator<String, AnyChild>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenReceivedPropertyIsOnlyIfAvailableSendableErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(onlyIfAvailable: true) let childBuilder: SendableErasedInstantiator<String, AnyChild>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let childBuilder: SendableErasedInstantiator<String, AnyChild>?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenReceivedAliasIsErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "childBuilder", ofType: ErasedInstantiator<String, AnyChild>.self) let renamedChildBuilder: ErasedInstantiator<String, AnyChild>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let renamedChildBuilder: ErasedInstantiator<String, AnyChild>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let childBuilder: Instantiator<Child>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let childBuilder: Instantiator<Child>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on an `Instantiator` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 34,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsSendableInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let childBuilder: SendableInstantiator<Child>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let childBuilder: SendableInstantiator<Child>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on a `SendableInstantiator` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 34,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let childBuilder: ErasedInstantiator<String, AnyChild>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let childBuilder: ErasedInstantiator<String, AnyChild>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on an `ErasedInstantiator` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 34,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsSendableErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let childBuilder: SendableErasedInstantiator<String, AnyChild>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let childBuilder: SendableErasedInstantiator<String, AnyChild>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on a `SendableErasedInstantiator` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 34,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let exportService: LazilyInstantiated<ExportService>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let exportService: LazilyInstantiated<ExportService>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on a `LazilyInstantiated` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, which then makes an instance of its own, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 35,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsSendableLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let exportService: SendableLazilyInstantiated<ExportService>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let exportService: SendableLazilyInstantiated<ExportService>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on a `SendableLazilyInstantiated` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, which then makes an instance of its own, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 35,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_warnsThatForwardingIsDeprecated_whenForwardedPropertyIsOptionalLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let exportService: LazilyInstantiated<ExportService>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let exportService: LazilyInstantiated<ExportService>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`@Forwarded` on a `LazilyInstantiated` property is deprecated and will be an error in SafeDI 3.0: declare it `@Instantiated` on this type, which then makes an instance of its own, or receive it with `@Received` from an ancestor that declares it, or forward the value it builds.",
						line: 2,
						column: 35,
						severity: .warning,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func propertyIsOnlyIfAvailableAndOptional_expandsWthoutIssue() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(onlyIfAvailable: true) let receivedA: AnyReceivedA?
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let receivedA: AnyReceivedA?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func propertyIsOnlyIfAvailableAndDoubleOptional_expandsWthoutIssue() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(onlyIfAvailable: true) let receivedA: AnyReceivedA??
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let receivedA: AnyReceivedA??
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func propertyLabelBeginsWithReservedPrefix_expandsWithoutIssue() {
			// `@Instantiable` reports a label that begins with the reserved prefix, so the property
			// macros do not report it a second time.
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Instantiated let __safeDI_editor: Editor
					@Received(fulfilledByDependencyNamed: "__safeDI_user", ofType: User.self) let userVendor: UserVendor
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let __safeDI_editor: Editor
					let userVendor: UserVendor
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedInstantiatorForwardsOptionalType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<String?, AnyService>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: ErasedInstantiator<String?, AnyService>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedGenericTypeHasOptionalArgument() {
			// Only the type a SafeDI wrapper builds must not be optional: `Cache` is the type SafeDI builds.
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let cache: Cache<Service?>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let cache: Cache<Service?>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenForwardedPropertyTypeIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Forwarded let name: String?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let name: String?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenReceivedPropertyTypeIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received let service: Service?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedExistentialSpelledWithAnyIsNotErased() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let service: any ServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: any ServiceProtocol
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedExistentialSpelledWithAnySetsErasureToFalse() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: false) let service: any ServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: any ServiceProtocol
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedInstantiatedPropertyTypeIsConcreteExistential() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let service: AnyServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: AnyServiceProtocol
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedInstantiatorErasesToConcreteExistential() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyServiceProtocol>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: ErasedInstantiator<(), AnyServiceProtocol>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedLazilyInstantiatedErasesToConcreteExistential() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let lazyService: LazilyInstantiated<AnyServiceProtocol>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let lazyService: LazilyInstantiated<AnyServiceProtocol>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedRenamePropertyTypeIsConcreteExistential() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, erasedToConcreteExistential: true) let erasedService: AnyServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let erasedService: AnyServiceProtocol
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedRenameOfInstantiatorIsNotSafeDIWrapper() {
			// A type of the project's own may take an instantiator in its initializer.
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true) let authFactory: AnyAuthFactory
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let authFactory: AnyAuthFactory
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedRenameOfFunctionIsSafeDIWrapper() {
			// A SafeDI wrapper's initializer takes a function, so a function dependency can be erased into one.
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "makeSecret", ofType: (() -> Secret).self, erasedToConcreteExistential: true) let secretBuilder: ErasedInstantiator<(), Secret>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let secretBuilder: ErasedInstantiator<(), Secret>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedRenameOfSendableFunctionIsOptionalSafeDIWrapper() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "makeSecret", ofType: (@Sendable () -> Secret)?.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let secretBuilder: SendableErasedInstantiator<(), Secret>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let secretBuilder: SendableErasedInstantiator<(), Secret>?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		// MARK: Fixit Tests

		@Test
		func fixit_addsFixitWhenInjectableParameterIsMutable() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @Instantiated var instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    var instantiatedA: InstantiatedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "A dependency cannot be a `var` unless a property wrapper decorates it: SafeDI does not pass changes to a dependency on to the types that receive it. Declare it with `let`.",
						line: 6,
						column: 19,
						severity: .error,
						fixIts: [FixItSpec(message: "Replace `var` with `let`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Replace `var` with `let`"],
				fixedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @Instantiated  let instantiatedA: InstantiatedA
				}
				""",
			)
		}

		@Test
		func fixit_doesNotAddFixitWhenInjectableParameterIsMutableWithPropertyWrapper() {
			assertMacroExpansion(
				"""
				import SwiftUI

				public struct ExampleView {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @ObservedObject
				    @Instantiated var instantiatedA: InstantiatedA

				    var body: some View {
				        Text("\\(ObjectIdentifier(instantiatedA))")
				    }
				}
				""",
				expandedSource: #"""
				import SwiftUI

				public struct ExampleView {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @ObservedObject
				    var instantiatedA: InstantiatedA

				    var body: some View {
				        Text("\(ObjectIdentifier(instantiatedA))")
				    }
				}
				"""#,
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedPropertyTypeIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let service: Service?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: Service`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 32,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let service: Service
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedPropertyTypeIsOptionalAndOnlyIfAvailableIsFalse() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: false) let service: Service?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: Service`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 56,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: false) let service: Service
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedPropertyFulfilledByTypeIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService") let service: ServiceProtocol?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: ServiceProtocol?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: ServiceProtocol`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 67,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: ServiceProtocol`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: ServiceProtocol`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService") let service: ServiceProtocol
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenErasedInstantiatedPropertyTypeIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let service: AnyService?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: AnyService?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: AnyService`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 102,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: AnyService`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: AnyService`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let service: AnyService
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedPropertyTypeIsImplicitlyUnwrappedOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let service: Service!
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service!
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: Service`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 32,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let service: Service
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedPropertyTypeIsSpelledAsOptionalOfType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let service: Optional<Service>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Optional<Service>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: Service`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 32,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let service: Service
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedInstantiatorIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let serviceBuilder: Instantiator<Service>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: Instantiator<Service>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `serviceBuilder: Instantiator<Service>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 39,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `serviceBuilder: Instantiator<Service>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `serviceBuilder: Instantiator<Service>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let serviceBuilder: Instantiator<Service>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedLazilyInstantiatedIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let service: LazilyInstantiated<Service>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: LazilyInstantiated<Service>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: LazilyInstantiated<Service>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 32,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: LazilyInstantiated<Service>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: LazilyInstantiated<Service>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let service: LazilyInstantiated<Service>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedErasedInstantiatorIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyService>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: ErasedInstantiator<(), AnyService>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `serviceBuilder: ErasedInstantiator<(), AnyService>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 109,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `serviceBuilder: ErasedInstantiator<(), AnyService>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `serviceBuilder: ErasedInstantiator<(), AnyService>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyService>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatorBuildsOptionalType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let serviceBuilder: Instantiator<Service?>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: Instantiator<Service?>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `serviceBuilder: Instantiator<Service>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 39,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `serviceBuilder: Instantiator<Service>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `serviceBuilder: Instantiator<Service>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let serviceBuilder: Instantiator<Service>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenLazilyInstantiatedCreatesOptionalType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let service: LazilyInstantiated<Service?>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: LazilyInstantiated<Service?>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `service: LazilyInstantiated<Service>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 32,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: LazilyInstantiated<Service>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: LazilyInstantiated<Service>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let service: LazilyInstantiated<Service>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenErasedInstantiatorBuildsOptionalType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyService?>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: ErasedInstantiator<(), AnyService?>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `serviceBuilder: ErasedInstantiator<(), AnyService>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 109,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `serviceBuilder: ErasedInstantiator<(), AnyService>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `serviceBuilder: ErasedInstantiator<(), AnyService>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), AnyService>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenOptionalInstantiatorBuildsOptionalType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let serviceBuilder: Instantiator<Service?>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: Instantiator<Service?>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `serviceBuilder: Instantiator<Service>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 39,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `serviceBuilder: Instantiator<Service>`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `serviceBuilder: Instantiator<Service>`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated let serviceBuilder: Instantiator<Service>
				}
				""",
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedOnlyIfAvailablePropertyTypeIsOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Service?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedOnlyIfAvailablePropertyIsFulfilledByType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", onlyIfAvailable: true) let service: (any ServiceProtocol)?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: (any ServiceProtocol)?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedOnlyIfAvailablePropertyIsErasedToConcreteExistential() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true, onlyIfAvailable: true) let service: AnyService?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: AnyService?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItAddingOptionality_whenInstantiatedOnlyIfAvailablePropertyTypeIsNotOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Service
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "An @Instantiated property declared with `onlyIfAvailable: true` is `nil` where no type that fulfills it is available, so its type must be optional, spelled with one `?`. Declare `service: Service?`.",
						line: 2,
						column: 55,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service?`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Service?
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingOptionality_whenInstantiatedOnlyIfAvailablePropertyTypeIsOptionalTwice() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Service??
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service??
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "An @Instantiated property declared with `onlyIfAvailable: true` is `nil` where no type that fulfills it is available, so its type must be optional, spelled with one `?`. Declare `service: Service?`.",
						line: 2,
						column: 55,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service?`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Service?
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItSpellingQuestionMark_whenInstantiatedOnlyIfAvailablePropertyTypeIsSpelledAsOptionalOfType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Optional<Service>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Optional<Service>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "An @Instantiated property declared with `onlyIfAvailable: true` is `nil` where no type that fulfills it is available, so its type must be optional, spelled with one `?`. Declare `service: Service?`.",
						line: 2,
						column: 55,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: Service?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: Service?`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Service?
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItParenthesizingExistential_whenInstantiatedOnlyIfAvailablePropertyTypeIsExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: any ServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: any ServiceProtocol
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "An @Instantiated property declared with `onlyIfAvailable: true` is `nil` where no type that fulfills it is available, so its type must be optional, spelled with one `?`. Declare `service: (any ServiceProtocol)?`.",
						line: 2,
						column: 55,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `service: (any ServiceProtocol)?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Declare `service: (any ServiceProtocol)?`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: (any ServiceProtocol)?
				}
				""",
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsOptionalInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Instantiator<Service>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Instantiator<Service>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `Instantiator`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsOptionalSendableInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: SendableInstantiator<Service>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: SendableInstantiator<Service>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `SendableInstantiator`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsOptionalLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: LazilyInstantiated<Service>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: LazilyInstantiated<Service>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `LazilyInstantiated`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsOptionalSendableLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: SendableLazilyInstantiated<Service>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: SendableLazilyInstantiated<Service>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `SendableLazilyInstantiated`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsOptionalErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", onlyIfAvailable: true) let service: ErasedInstantiator<(), AnyService>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: ErasedInstantiator<(), AnyService>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `ErasedInstantiator`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsOptionalSendableErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultService", onlyIfAvailable: true) let service: SendableErasedInstantiator<(), AnyService>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: SendableErasedInstantiator<(), AnyService>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `SendableErasedInstantiator`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailablePropertyIsInstantiatorThatIsNotOptional() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: true) let service: Instantiator<Service>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Instantiator<Service>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`onlyIfAvailable: true` is not supported on an @Instantiated `Instantiator`. SafeDI instantiates only if available a property whose own type it creates, such as `service: Service?`.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedOnlyIfAvailableIsAnInvalidType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(onlyIfAvailable: ExampleService.onlyIfAvailable) let service: Service?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: Service?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `onlyIfAvailable` must be a Bool literal (`true` or `false`).",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedInstantiatedPropertyTypeIsExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let service: any ServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: any ServiceProtocol
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 95,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let service: any ServiceProtocol
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedInstantiatedPropertyTypeIsCompositionSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let service: any ServiceProtocol & Sendable
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: any ServiceProtocol & Sendable
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 95,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let service: any ServiceProtocol & Sendable
				}
				""",
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenInstantiatedCompositionIsNotErased() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let service: ServiceProtocol & Sendable
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: ServiceProtocol & Sendable
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedInstantiatedPropertyTypeIsComposition() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let service: ServiceProtocol & Sendable
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let service: ServiceProtocol & Sendable
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 95,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let service: ServiceProtocol & Sendable
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedInstantiatorBuildsComposition() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), ServiceProtocol & Sendable>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: ErasedInstantiator<(), ServiceProtocol & Sendable>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 102,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let serviceBuilder: ErasedInstantiator<(), ServiceProtocol & Sendable>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedRenamePropertyTypeIsComposition() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, erasedToConcreteExistential: true) let erasedService: ServiceProtocol & Sendable
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let erasedService: ServiceProtocol & Sendable
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 130,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let erasedService: ServiceProtocol & Sendable
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedInstantiatorBuildsExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let serviceBuilder: ErasedInstantiator<(), any ServiceProtocol>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: ErasedInstantiator<(), any ServiceProtocol>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 102,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let serviceBuilder: ErasedInstantiator<(), any ServiceProtocol>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedSendableErasedInstantiatorBuildsExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let serviceBuilder: SendableErasedInstantiator<(), any ServiceProtocol>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let serviceBuilder: SendableErasedInstantiator<(), any ServiceProtocol>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 102,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let serviceBuilder: SendableErasedInstantiator<(), any ServiceProtocol>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedLazilyInstantiatedCreatesExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let lazyService: LazilyInstantiated<any ServiceProtocol>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let lazyService: LazilyInstantiated<any ServiceProtocol>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 99,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let lazyService: LazilyInstantiated<any ServiceProtocol>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedSendableLazilyInstantiatedCreatesExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let lazyService: SendableLazilyInstantiated<any ServiceProtocol>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let lazyService: SendableLazilyInstantiated<any ServiceProtocol>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 99,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "Service") let lazyService: SendableLazilyInstantiated<any ServiceProtocol>
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedRenamePropertyTypeIsExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, erasedToConcreteExistential: true) let erasedService: any ServiceProtocol
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let erasedService: any ServiceProtocol
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 130,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let erasedService: any ServiceProtocol
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedOnlyIfAvailableRenamePropertyTypeIsOptionalExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let erasedService: (any ServiceProtocol)?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let erasedService: (any ServiceProtocol)?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 153,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) let erasedService: (any ServiceProtocol)?
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItRemovingErasure_whenErasedRenameOfOptionalDependencyPropertyTypeIsOptionalExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service?.self, erasedToConcreteExistential: true) let erasedService: (any ServiceProtocol)?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let erasedService: (any ServiceProtocol)?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the instance to a no-label initializer of the existential it is erased to, and an existential spelled with `any` or as a composition (`P & Q`) has none. Without the argument, the instance is assigned to the existential.",
						line: 2,
						column: 131,
						severity: .error,
						fixIts: [FixItSpec(message: "Remove `erasedToConcreteExistential: true`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Remove `erasedToConcreteExistential: true`"],
				fixedSource: """
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "service", ofType: Service?.self) let erasedService: (any ServiceProtocol)?
				}
				""",
			)
		}

		// MARK: Error tests

		@Test
		func throwsErrorWhenUsingFulfilledByTypeOnInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "LoginViewController") let loginViewControllerBuilder: Instantiator<UIViewController>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let loginViewControllerBuilder: Instantiator<UIViewController>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `fulfilledByType` cannot be used on an `Instantiator` or `SendableInstantiator`. Use an `ErasedInstantiator` or `SendableErasedInstantiator` instead.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedInstantiatorUsedWithoutFulfilledByTypeArgument() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let loginViewControllerBuilder: ErasedInstantiator<UIViewController>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let loginViewControllerBuilder: ErasedInstantiator<UIViewController>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "An @Instantiated `ErasedInstantiator` or `SendableErasedInstantiator` property must name the type it builds with the argument `fulfilledByType`, such as `@Instantiated(fulfilledByType: \"DefaultService\")`. Use an `Instantiator` or `SendableInstantiator` when the property’s type is the type it builds.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInstantiatedLazilyInstantiatedBuildsAnInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "An @Instantiated `LazilyInstantiated` cannot build `Instantiator<Screen>`, which is itself a SafeDI wrapper: SafeDI builds a wrapper’s value from an `@Instantiable` type. Declare the property as `Instantiator<Screen>`, or as a `LazilyInstantiated` of the type the inner wrapper builds.",
						line: 2,
						column: 42,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test(arguments: [
			"Instantiator",
			"SendableInstantiator",
			"LazilyInstantiated",
			"SendableLazilyInstantiated",
			"ErasedInstantiator<(), Screen>",
			"SendableErasedInstantiator<(), Screen>",
		])
		func throwsErrorWhenInstantiatedWrapperBuildsAWrapper_forEachOuterAndInnerWrapper(innerWrapper: String) {
			let innerType = innerWrapper.contains("<") ? innerWrapper : "\(innerWrapper)<Screen>"
			for (outerWrapper, propertyType, attribute) in [
				("Instantiator", "Instantiator<\(innerType)>", "@Instantiated"),
				("SendableInstantiator", "SendableInstantiator<\(innerType)>", "@Instantiated"),
				("LazilyInstantiated", "LazilyInstantiated<\(innerType)>", "@Instantiated"),
				("SendableLazilyInstantiated", "SendableLazilyInstantiated<\(innerType)>", "@Instantiated"),
				("ErasedInstantiator", "ErasedInstantiator<(), \(innerType)>", "@Instantiated(fulfilledByType: \"DefaultScreen\")"),
				("SendableErasedInstantiator", "SendableErasedInstantiator<(), \(innerType)>", "@Instantiated(fulfilledByType: \"DefaultScreen\")"),
			] {
				let declaration = "    \(attribute) let screenBuilder: "
				assertMacroExpansion(
					"""
					public struct ExampleService {
					\(declaration)\(propertyType)
					}
					""",
					expandedSource: """
					public struct ExampleService {
					    let screenBuilder: \(propertyType)
					}
					""",
					diagnostics: [
						DiagnosticSpec(
							message: "An @Instantiated `\(outerWrapper)` cannot build `\(innerType)`, which is itself a SafeDI wrapper: SafeDI builds a wrapper’s value from an `@Instantiable` type. Declare the property as `\(innerType)`, or as a `\(outerWrapper)` of the type the inner wrapper builds.",
							line: 2,
							column: declaration.count + 1,
							severity: .error,
						),
					],
					macros: injectableTestMacros,
				)
			}
		}

		@Test
		func throwsErrorWhenInstantiatedWrapperBuildsAnOptionalWrapper_besideTheOptionalTypeError() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>?>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>?>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "SafeDI always creates an @Instantiated property, so its type must not be optional. Declare `lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>>`, or receive it with `@Received(onlyIfAvailable: true)` where it may be absent.",
						line: 2,
						column: 42,
						severity: .error,
						fixIts: [FixItSpec(message: "Declare `lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>>`")],
					),
					DiagnosticSpec(
						message: "An @Instantiated `LazilyInstantiated` cannot build `Instantiator<Screen>`, which is itself a SafeDI wrapper: SafeDI builds a wrapper’s value from an `@Instantiable` type. Declare the property as `Instantiator<Screen>`, or as a `LazilyInstantiated` of the type the inner wrapper builds.",
						line: 2,
						column: 42,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_reportsNoError_whenInstantiatedWrapperBuildsATypeNestedInAWrapper() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated let badgeBuilder: LazilyInstantiated<Instantiator<Badge>.Builder>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let badgeBuilder: LazilyInstantiated<Instantiator<Badge>.Builder>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_reportsNoError_whenErasedInstantiatorForwardsAWrapperArgument() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Instantiated(fulfilledByType: "DefaultScreen") let screenBuilder: ErasedInstantiator<Instantiator<Badge>, Screen>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let screenBuilder: ErasedInstantiator<Instantiator<Badge>, Screen>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_reportsNoError_whenReceivedWrapperHoldsAWrapper() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received let lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let lazyScreenBuilder: LazilyInstantiated<Instantiator<Screen>>
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenInjectableMacroAttachedtoStaticProperty() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @Received static let instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    static let instantiatedA: InstantiatedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Received cannot decorate a `static` property. Make it an instance property.",
						line: 6,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenOnProtocol() {
			assertMacroExpansion(
				"""
				@Instantiated
				protocol ExampleService {}
				""",
				expandedSource: """
				protocol ExampleService {}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiated must decorate an instance property.",
						line: 1,
						column: 1,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenFulfilledByTypeIsNotALiteral() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    static let fulfilledByType = "ConcreteType"
				    @Instantiated(fulfilledByType: fulfilledByType) let instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    static let fulfilledByType = "ConcreteType"
				    let instantiatedA: InstantiatedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `fulfilledByType` must be a string literal.",
						line: 7,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenFulfilledByTypeIsNotAStringExpression() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    static let fulfilledByType = "ConcreteType"
				    @Instantiated(fulfilledByType: "\\(Self.fulfilledByType)") let instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    static let fulfilledByType = "ConcreteType"
				    let instantiatedA: InstantiatedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `fulfilledByType` must be a string literal.",
						line: 7,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenFulfilledByTypeIsAnOptionalType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @Instantiated(fulfilledByType: "ConcreteType?") let instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    let instantiatedA: InstantiatedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `fulfilledByType` must name a type, such as \"DefaultService\" or \"Module.DefaultService\", not an optional, existential, composition, metatype, collection, tuple, or closure type.",
						line: 6,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenFulfilledByTypeIsAnImplicitlyUnwrappedType() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    @Instantiated(fulfilledByType: "ConcreteType!") let instantiatedA: InstantiatedA
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    init(instantiatedA: InstantiatedA) {
				        self.instantiatedA = instantiatedA
				    }

				    let instantiatedA: InstantiatedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `fulfilledByType` must name a type, such as \"DefaultService\" or \"Module.DefaultService\", not an optional, existential, composition, metatype, collection, tuple, or closure type.",
						line: 6,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenfulfilledByDependencyNamedIsNotAStringLiteral() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
				    static let instantiatedAName: StaticString = "instantiatedA"
				    @Received(fulfilledByDependencyNamed: instantiatedAName, ofType: InstantiatedA.self) let receivedA: ReceivedA
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
				    static let instantiatedAName: StaticString = "instantiatedA"
				    let receivedA: ReceivedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `fulfilledByDependencyNamed` must be a string literal.",
						line: 4,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenOfTypeIsAnInvalidType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "instantiatedA", ofType: "InstantiatedA") let receivedA: ReceivedA
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
				    let receivedA: ReceivedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `ofType` must be a type literal, such as `Service.self`.",
						line: 3,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenIsExistentialIsAnInvalidType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
				    static let erasedToConcreteExistential = true
				    @Received(fulfilledByDependencyNamed: "receivedA", ofType: ReceivedA.self, erasedToConcreteExistential: erasedToConcreteExistential) let receivedA: AnyReceivedA
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
				    static let erasedToConcreteExistential = true
				    let receivedA: AnyReceivedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `erasedToConcreteExistential` must be a Bool literal (`true` or `false`).",
						line: 4,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenOnlyIfAvailableIsAnInvalidType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					static let onlyIfAvailable = true
					@Received(onlyIfAvailable: onlyIfAvailable) let receivedA: AnyReceivedA?
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					static let onlyIfAvailable = true
					let receivedA: AnyReceivedA?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The argument `onlyIfAvailable` must be a Bool literal (`true` or `false`).",
						line: 4,
						column: 2,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenOnlyIfAvailableIsNotOptional() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(onlyIfAvailable: true) let receivedA: AnyReceivedA
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let receivedA: AnyReceivedA
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The type of a property received with `onlyIfAvailable: true` must be optional, spelled with `?`.",
						line: 3,
						column: 39,
						severity: .error,
						fixIts: [FixItSpec(message: "Mark the type as optional using `?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Mark the type as optional using `?`"],
				fixedSource: """
				@Instantiable
				public struct ExampleService {
					@Received(onlyIfAvailable: true) let receivedA: AnyReceivedA?
				}
				""",
			)
		}

		@Test
		func expansion_producesDiagnosticWithFixItAddingOptionality_whenErasedRenameOfOptionalDependencyIsNotOptional() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(fulfilledByDependencyNamed: "token", ofType: Secret?.self, erasedToConcreteExistential: true) let auth: AnyAuth
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let auth: AnyAuth
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`ofType:` names an optional dependency, so a property that receives it with `erasedToConcreteExistential: true` is `nil` where the dependency is. Its type must be optional, spelled with `?`.",
						line: 3,
						column: 110,
						severity: .error,
						fixIts: [FixItSpec(message: "Mark the type as optional using `?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Mark the type as optional using `?`"],
				fixedSource: """
				@Instantiable
				public struct ExampleService {
					@Received(fulfilledByDependencyNamed: "token", ofType: Secret?.self, erasedToConcreteExistential: true) let auth: AnyAuth?
				}
				""",
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenErasedRenameOfOptionalDependencyIsOptional() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(fulfilledByDependencyNamed: "token", ofType: Secret?.self, erasedToConcreteExistential: true) let auth: AnyAuth?
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let auth: AnyAuth?
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_expandsWithoutIssue_whenRenameOfOptionalDependencyIsNotErased() {
			// Without erasure the property is bound to the dependency itself, so the compiler checks its type.
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(fulfilledByDependencyNamed: "token", ofType: Secret?.self) let auth: any Auth
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let auth: any Auth
				}
				""",
				macros: injectableTestMacros,
			)
		}

		@Test
		func expansion_producesOnlyOnlyIfAvailableDiagnostic_whenErasedOnlyIfAvailableRenameOfOptionalDependencyIsNotOptional() {
			assertMacroExpansion(
				"""
				@Instantiable
				public struct ExampleService {
					@Received(fulfilledByDependencyNamed: "token", ofType: Secret?.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let auth: AnyAuth
				}
				""",
				expandedSource: """
				@Instantiable
				public struct ExampleService {
					let auth: AnyAuth
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "The type of a property received with `onlyIfAvailable: true` must be optional, spelled with `?`.",
						line: 3,
						column: 133,
						severity: .error,
						fixIts: [FixItSpec(message: "Mark the type as optional using `?`")],
					),
				],
				macros: injectableTestMacros,
				applyFixIts: ["Mark the type as optional using `?`"],
				fixedSource: """
				@Instantiable
				public struct ExampleService {
					@Received(fulfilledByDependencyNamed: "token", ofType: Secret?.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let auth: AnyAuth?
				}
				""",
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true) let auth: ErasedInstantiator<(), AnyAuth>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: ErasedInstantiator<(), AnyAuth>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `ErasedInstantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsSendableErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true) let auth: SendableErasedInstantiator<(), AnyAuth>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: SendableErasedInstantiator<(), AnyAuth>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `SendableErasedInstantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true) let auth: Instantiator<Secret>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: Instantiator<Secret>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `Instantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsSendableInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true) let auth: SendableInstantiator<Secret>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: SendableInstantiator<Secret>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `SendableInstantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "lazySecret", ofType: LazilyInstantiated<Secret>.self, erasedToConcreteExistential: true) let auth: LazilyInstantiated<AnyAuth>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: LazilyInstantiated<AnyAuth>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `LazilyInstantiated`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsSendableLazilyInstantiated() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "lazySecret", ofType: SendableLazilyInstantiated<Secret>.self, erasedToConcreteExistential: true) let auth: SendableLazilyInstantiated<AnyAuth>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: SendableLazilyInstantiated<AnyAuth>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `SendableLazilyInstantiated`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenameOfConstantPropertyTypeIsErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secret", ofType: Secret.self, erasedToConcreteExistential: true) let auth: ErasedInstantiator<(), AnyAuth>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: ErasedInstantiator<(), AnyAuth>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `ErasedInstantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedOnlyIfAvailableRenamePropertyTypeIsOptionalErasedInstantiator() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let auth: ErasedInstantiator<(), AnyAuth>?
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: ErasedInstantiator<(), AnyAuth>?
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `ErasedInstantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}

		@Test
		func throwsErrorWhenErasedRenamePropertyTypeIsErasedInstantiatorBuildingExistentialSpelledWithAny() {
			assertMacroExpansion(
				"""
				public struct ExampleService {
				    @Received(fulfilledByDependencyNamed: "secretBuilder", ofType: Instantiator<Secret>.self, erasedToConcreteExistential: true) let auth: ErasedInstantiator<(), any Auth>
				}
				""",
				expandedSource: """
				public struct ExampleService {
				    let auth: ErasedInstantiator<(), any Auth>
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`erasedToConcreteExistential: true` passes the renamed dependency to a no-label initializer of the property’s type, and `ErasedInstantiator`’s initializer takes a closure that builds the value, not an instance. Erase where the wrapper is instantiated, with `@Instantiated(fulfilledByType:erasedToConcreteExistential:)`, and receive the erased wrapper, or erase into a type whose initializer takes the dependency.",
						line: 2,
						column: 5,
						severity: .error,
					),
				],
				macros: injectableTestMacros,
			)
		}
	}
#endif
