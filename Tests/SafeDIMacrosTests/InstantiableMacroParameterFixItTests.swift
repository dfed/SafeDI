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

import SafeDICore
import SwiftSyntaxMacros
import SwiftSyntaxMacrosGenericTestSupport
import Testing

#if canImport(SafeDIMacros)
	@testable import SafeDIMacros

	/// The fix-its that give a type’s initializer or hand-written mock method a parameter for each of its properties: each
	/// keeps the parameters no property takes, whatever they are named, and compiles once it is applied.
	struct InstantiableMacroParameterFixItTests {
		@Test
		func declaration_fixit_keepsEveryUnusedParameter_whenInitializerHasTwoUnusedParametersOfOneType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(first _: Int = 0, second _: Int = 0) { x = X() }

					@Instantiated public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(first _: Int = 0, second _: Int = 0) { x = X() }

					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(first _: Int = 0, x: X, second _: Int = 0) { self.x = X() }

					@Instantiated public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_keepsEveryUnusedParameter_whenInitializerHasTwoUnusedParametersWithoutLabels() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(_: Int = 0, _: Int = 0) { x = X() }

					@Instantiated public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(_: Int = 0, _: Int = 0) { x = X() }

					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(_: Int = 0, x: X, _: Int = 0) { self.x = X() }

					@Instantiated public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_keepsUnusedParametersInSourceOrder_whenInitializerHasSixOfOneType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(first _: Int = 1, second _: Int = 2, third _: Int = 3, fourth _: Int = 4, fifth _: Int = 5, sixth _: Int = 6) {
						self.x = x
					}

					@Instantiated public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(first _: Int = 1, second _: Int = 2, third _: Int = 3, fourth _: Int = 4, fifth _: Int = 5, sixth _: Int = 6) {
						self.x = x
					}

					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(first _: Int = 1, x: X, second _: Int = 2, third _: Int = 3, fourth _: Int = 4, fifth _: Int = 5, sixth _: Int = 6) {
						self.x = x
					}

					@Instantiated public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_declaresOneParameter_whenPropertyAndInitializerParameterAreDeclaredTwice() {
			// Swift rejects the class itself, whose properties share a name.
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(x: X, x: X, stamp: Int = 0) { self.x = x }

					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(x: X, x: X, stamp: Int = 0) { self.x = x }

					public let x: X
					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(x: X, stamp: Int = 0) { self.x = x }

					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_declaresOneParameter_whenPropertyIsDeclaredTwiceAndInitializerTakesNeither() {
			// Swift rejects the class itself, whose properties share a name.
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(first _: Int = 0, second _: Int = 0) {}

					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(first _: Int = 0, second _: Int = 0) {}

					public let x: X
					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`, `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X, x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X, x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(first _: Int = 0, x: X, second _: Int = 0) {
				self.x = x}

					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_replacesParameter_whenDefaultValuedParameterHasPropertysNameAndAnotherType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(x: Int = 0, stamp: Int = 0) {
						self.x = x
					}

					@Instantiated public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(x: Int = 0, stamp: Int = 0) {
						self.x = x
					}

					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(x: X, stamp: Int = 0) {
						self.x = x
					}

					@Instantiated public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_spellsSelfOnlyBeforePropertys_whenBodyAssignsPropertiesAndLocalWithoutSelf() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init() {
						var count = 0
						count = 1
						x = X(count)
						`y` = Y()
					}

					@Instantiated public let x: X
					@Instantiated public let y: Y
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init() {
						var count = 0
						count = 1
						x = X(count)
						`y` = Y()
					}

					public let x: X
					public let y: Y
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`, `y: Y`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X, y: Y"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X, y: Y",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(
				x: X,
				y: Y
				) {
						var count = 0
						count = 1
						self.x = X(count)
						self.`y` = Y()
					}

					@Instantiated public let x: X
					@Instantiated public let y: Y
				}
				""",
			)
		}

		@Test
		func declaration_fixit_keepsAssignmentOfLocal_whenBodyAssignsLocalOfPropertysNameToProperty() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init() {
						var x = X()
						x = X(1)
						self.x = x
					}

					@Instantiated public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init() {
						var x = X()
						x = X(1)
						self.x = x
					}

					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `x: X`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(x: X) {
						var x = X()
						x = X(1)
						self.x = x
					}

					@Instantiated public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_addsAssignmentOnItsOwnLine_whenBodyIsOnOneLine() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(x: X) { self.x = x }

					@Instantiated public let x: X
					@Instantiated public let y: Y
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(x: X) { self.x = x }

					public let x: X
					public let y: Y
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `y: Y`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for y: Y"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for y: Y",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(
				x: X,
				y: Y
				) { self.x = x
				self.y = y}

					@Instantiated public let x: X
					@Instantiated public let y: Y
				}
				""",
			)
		}

		@Test
		func declaration_fixit_keepsStatementsInOrder_whenAssignmentReadsLocalDeclaredBeforeIt() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(x: X) {
						let made = Y(x)
						self.x = x
						self.y = made
					}

					@Instantiated public let x: X
					@Instantiated public let y: Y
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(x: X) {
						let made = Y(x)
						self.x = x
						self.y = made
					}

					public let x: X
					public let y: Y
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property. This initializer has no parameter for `y: Y`.",
						line: 3,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add arguments for y: Y"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add arguments for y: Y",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(
				x: X,
				y: Y
				) {
						let made = Y(x)
						self.x = x
						self.y = made
					}

					@Instantiated public let x: X
					@Instantiated public let y: Y
				}
				""",
			)
		}

		@Test
		func declaration_fixit_keepsEveryUnusedMockParameter_whenMockMethodHasTwoUnusedParametersOfOneType() {
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					public init(x: X, onTap: @escaping () -> Void) {
						self.x = x
						self.onTap = onTap
					}

					public static func mock(onTap: @escaping () -> Void, first _: Int = 0, second _: Int = 0) -> B { B(x: X(), onTap: onTap) }

					@Instantiated public let x: X
					@Received public let onTap: () -> Void
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(x: X, onTap: @escaping () -> Void) {
						self.x = x
						self.onTap = onTap
					}

					public static func mock(onTap: @escaping () -> Void, first _: Int = 0, second _: Int = 0) -> B { B(x: X(), onTap: onTap) }

					public let x: X
					public let onTap: () -> Void
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "This `mock()` method has no parameter for `x: X`. A hand-written mock must take a parameter for each @Instantiated, @Received, or @Forwarded-decorated property; extra parameters with default values are allowed.",
						line: 8,
						column: 2,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add `mock()` arguments for x: X"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add `mock()` arguments for x: X",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
					public init(x: X, onTap: @escaping () -> Void) {
						self.x = x
						self.onTap = onTap
					}

					public static func mock(x: X, onTap: @escaping () -> Void, first _: Int = 0, second _: Int = 0) -> B { B(x: X(), onTap: onTap) }

					@Instantiated public let x: X
					@Received public let onTap: () -> Void
				}
				""",
			)
		}

		@Test
		func declaration_fixit_addsInitializerWithOneParameter_whenPropertyIsDeclaredTwice() {
			// Swift rejects the class itself, whose properties share a name.
			assertMacroExpansion(
				"""
				@Instantiable
				public final class B: Instantiable {
					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public let x: X
					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable-decorated type must have an initializer with a parameter for each @Instantiated, @Received, or @Forwarded-decorated property.",
						line: 2,
						column: 36,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add required initializer"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add required initializer",
				],
				fixedSource: """
				@Instantiable
				public final class B: Instantiable {
				public init(x: X) {
				self.x = x
				}

					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
			)
		}

		@Test
		func declaration_fixit_addsMockOnlyStubWithOneParameter_whenPropertyIsDeclaredTwice() {
			// Swift rejects the class itself, whose properties share a name.
			assertMacroExpansion(
				"""
				@Instantiable(mockOnly: true)
				public final class B {
					@Instantiated public let x: X
					@Received public let x: X
				}
				""",
				expandedSource: """
				public final class B {
					public let x: X
					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "@Instantiable(mockOnly: true) requires a `static func mock(…) -> B` method.",
						line: 1,
						column: 1,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add `public static func mock(…) -> B` method"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add `public static func mock(…) -> B` method",
				],
				fixedSource: """
				@Instantiable(mockOnly: true)
				public final class B {
					@Instantiated public let x: X
					@Received public let x: X
				public static func mock(x: X) -> B {B(x: x)}


				}
				""",
			)
		}

		@Test
		func declaration_fixit_addsCustomMockStubWithOneParameter_whenPropertyIsDeclaredTwice() {
			// Swift rejects the class itself, whose properties share a name.
			assertMacroExpansion(
				"""
				@Instantiable(generateMock: true, customMockName: "customMock")
				public final class B: Instantiable {
					public init(x: X) { self.x = x }

					@Instantiated public let x: X
					@Instantiated public let x: X
				}
				""",
				expandedSource: """
				public final class B: Instantiable {
					public init(x: X) { self.x = x }

					public let x: X
					public let x: X
				}
				""",
				diagnostics: [
					DiagnosticSpec(
						message: "`customMockName` names `customMock`, but this declaration has no method named `customMock`. Add a `static func customMock(…)` method.",
						line: 1,
						column: 1,
						severity: .error,
						fixIts: [
							FixItSpec(message: "Add `public static func customMock(…)` method"),
						],
					),
				],
				macros: instantiableTestMacros,
				applyFixIts: [
					"Add `public static func customMock(…)` method",
				],
				fixedSource: """
				@Instantiable(generateMock: true, customMockName: "customMock")
				public final class B: Instantiable {
					public init(x: X) { self.x = x }

					@Instantiated public let x: X
					@Instantiated public let x: X
				public static func customMock(x: X) -> B {B(x: x)}


				}
				""",
			)
		}
	}
#endif
