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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A public mock that builds one type both for a property of the mocked type and for what a type beneath it receives under the
/// same label in another form. The mock names the second one’s case apart, and a place beneath it is still filled by its rules.
struct SafeDIToolPublicMockTypeBuiltInTwoFormsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: ["Shelf", "LazilyInstantiated<Shelf>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenFillOpensLoopThatPublicMockBuildsForReceiverInAnotherForm(vaultsForm: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):5:5: error: SafeDI cannot fill the builder for `Shelf`’s `keeper: any Keeping` (`keeper` of `keeper_KeepingBuilder`) in `Vault`’s dependency tree: `Keeper`, which fills it, instantiates `shelf: Instantiator<Shelf>`, which `Vault`’s tree is building where it builds `keeper` (Vault -> shelf -> Shelf -> keeper -> Keeper -> shelf, and other ways to the same place). Code generated outside module `Library` cannot refer to the function `Vault`’s initializer builds `Shelf` with, and building it again would hand it other values than `Vault`’s tree holds. Instantiate `Vault` where `Keeper` builds `Shelf` (`@Instantiated let vaultBuilder: Instantiator<Vault>`), so the cycle re-enters through the initializer SafeDI generates for `Vault`; declare an @Instantiable type that fulfills `Keeper` in module `Library` or a module it lists among its SafeDI dependencies; or give `shelf` on `Keeper` another label, so the cycle closes at `keeper` itself.
			\(fixtures["Library"]!["Library.swift"]):10:5: note: `Vault`’s mock builds `shelf: Instantiator<Shelf>`, which `Guide` receives here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(vaultsForm: vaultsForm, reversed: reversed),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoLazyWrapperNothingReads_whenNearerDeclarationHidesValueMockTakes(reversed: Bool) async throws {
		func inOrder(_ reader: String, _ pinned: String, separatedBy separator: String) -> String {
			(reversed ? [pinned, reader] : [reader, pinned]).joined(separator: separator)
		}

		// `Pinned` receives a builder labeled `lamp`, which hides the `Lamp` that `Page.mock()` takes from the `Reader` beneath it.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["App.swift": """
			public final class Lamp: Sendable {
			    public init() {}
			}
			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
			    public init(first: First, pinned: Pinned) { self.first = first; self.pinned = pinned }
			    @Instantiated let first: First
			    @Instantiated let pinned: Pinned
			}
			@Instantiable
			public final class First: Instantiable {
			    public init(lamp: Lamp) { self.lamp = lamp }
			    @Received let lamp: Lamp
			}
			@Instantiable
			public final class Owner: Instantiable {
			    public init(\(inOrder("reader: Reader", "pinned: Pinned", separatedBy: ", "))) { self.reader = reader; self.pinned = pinned }
			    \(inOrder("@Instantiated let reader: Reader", "@Instantiated let pinned: Pinned", separatedBy: "\n    "))
			}
			@Instantiable
			public final class Pinned: Instantiable {
			    public init(lamp: SendableInstantiator<Owner>) { self.lamp = lamp }
			    @Received let lamp: SendableInstantiator<Owner>
			}
			@Instantiable
			public final class Reader: Instantiable {
			    public init(lamp: LazilyInstantiated<Lamp>?) { self.lamp = lamp }
			    @Received(onlyIfAvailable: true) let lamp: LazilyInstantiated<Lamp>?
			}
			"""])],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Page {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            first: ((Lamp) -> First)? = nil,
		            lamp: Owner.SafeDIMockConfiguration = .init(),
		            pinned: ((SendableInstantiator<Owner>) -> Pinned)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first,
		                lamp: lamp,
		                pinned: pinned
		            )
		        }

		        var first: ((Lamp) -> First)? { __safeDI_storage.first }
		        var lamp: Owner.SafeDIMockConfiguration { __safeDI_storage.lamp }
		        var pinned: ((SendableInstantiator<Owner>) -> Pinned)? { __safeDI_storage.pinned }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: ((Lamp) -> First)?,
		                lamp: Owner.SafeDIMockConfiguration,
		                pinned: ((SendableInstantiator<Owner>) -> Pinned)?
		            ) {
		                self.first = first
		                self.lamp = lamp
		                self.pinned = pinned
		            }

		            let first: ((Lamp) -> First)?
		            let lamp: Owner.SafeDIMockConfiguration
		            let pinned: ((SendableInstantiator<Owner>) -> Pinned)?
		        }
		    }

		    static func mock(
		        lamp_Lamp: Lamp,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Page {
		        let first = if let safeDIBuilder = safeDIOverrides.first { safeDIBuilder(lamp_Lamp) } else { First(lamp: lamp_Lamp) }
		        @Sendable nonisolated func __safeDI_lamp(lamp: SendableInstantiator<Owner>, safeDIOverrides: Owner.SafeDIMockConfiguration) -> Owner {
		            \(inOrder("let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(lamp: nil) }", "let pinned = if let safeDIBuilder = safeDIOverrides.pinned { safeDIBuilder(lamp) } else { Pinned(lamp: lamp) }", separatedBy: "\n            "))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(\(inOrder("reader", "pinned", separatedBy: ", "))) } else { Owner(\(inOrder("reader: reader", "pinned: pinned", separatedBy: ", "))) }
		        }
		        let __safeDI_lamp__overrides = safeDIOverrides.lamp
		        @Sendable nonisolated func __safeDI_make_lamp() -> SendableInstantiator<Owner> {
		            SendableInstantiator<Owner> {
		                __safeDI_lamp(lamp: __safeDI_make_lamp(), safeDIOverrides: __safeDI_lamp__overrides)
		            }
		        }
		        let lamp = __safeDI_make_lamp()
		        let pinned = if let safeDIBuilder = safeDIOverrides.pinned { safeDIBuilder(lamp) } else { Pinned(lamp: lamp) }
		        return Page(first: first, pinned: pinned)
		    }
		}
		#endif

		#if DEBUG
		extension Owner {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            \(inOrder("reader: (@Sendable (LazilyInstantiated<Lamp>?) -> Reader)? = nil,", "pinned: (@Sendable (SendableInstantiator<Owner>) -> Pinned)? = nil,", separatedBy: "\n            "))
		            _ safeDIBuilder: (@Sendable (\(inOrder("Reader", "Pinned", separatedBy: ", "))) -> Owner)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                \(inOrder("reader: reader,", "pinned: pinned,", separatedBy: "\n                "))
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        \(inOrder("var reader: (@Sendable (LazilyInstantiated<Lamp>?) -> Reader)? { __safeDI_storage.reader }", "var pinned: (@Sendable (SendableInstantiator<Owner>) -> Pinned)? { __safeDI_storage.pinned }", separatedBy: "\n        "))
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (\(inOrder("Reader", "Pinned", separatedBy: ", "))) -> Owner)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                \(inOrder("reader: (@Sendable (LazilyInstantiated<Lamp>?) -> Reader)?,", "pinned: (@Sendable (SendableInstantiator<Owner>) -> Pinned)?,", separatedBy: "\n                "))
		                safeDIBuilder: (@Sendable (\(inOrder("Reader", "Pinned", separatedBy: ", "))) -> Owner)?
		            ) {
		                \(inOrder("self.reader = reader", "self.pinned = pinned", separatedBy: "\n                "))
		                self.safeDIBuilder = safeDIBuilder
		            }

		            \(inOrder("let reader: (@Sendable (LazilyInstantiated<Lamp>?) -> Reader)?", "let pinned: (@Sendable (SendableInstantiator<Owner>) -> Pinned)?", separatedBy: "\n            "))
		            let safeDIBuilder: (@Sendable (\(inOrder("Reader", "Pinned", separatedBy: ", "))) -> Owner)?
		        }
		    }
		}
		#endif

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func modules(vaultsForm: String, reversed: Bool) -> [ModuleFixture] {
		let declared = [("@Instantiated", "shelf: \(vaultsForm)"), ("@Received", "guideBuilder: Instantiator<Guide>")]
		let properties = reversed ? declared.reversed() : declared
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": """
			public protocol Keeping {}
			@Instantiable
			public struct Shelf: Instantiable {
			    public init(keeper: any Keeping) { self.keeper = keeper }
			    @Instantiated(fulfilledByType: "Keeper") let keeper: any Keeping
			}
			@Instantiable
			public struct Guide: Instantiable {
			    public init(shelf: Instantiator<Shelf>) { self.shelf = shelf }
			    @Received let shelf: Instantiator<Shelf>
			}
			@Instantiable(generateMock: .public)
			public struct Vault: Instantiable {
			    package init(\(properties.map(\.1).joined(separator: ", "))) { self.shelf = shelf; self.guideBuilder = guideBuilder }
			\(properties.map { "    \($0.0) let \($0.1)" }.joined(separator: "\n"))
			}
			"""]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["App.swift": """
			import Library
			@Instantiable(fulfillingAdditionalTypes: [Keeping.self])
			public final class Keeper: Instantiable, Keeping {
			    public init(shelf: Instantiator<Shelf>) { self.shelf = shelf }
			    @Instantiated let shelf: Instantiator<Shelf>
			}
			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(vault: Vault) { self.vault = vault }
			    @Instantiated let vault: Vault
			}
			"""], dependencies: ["Library"]),
		]
	}
}
