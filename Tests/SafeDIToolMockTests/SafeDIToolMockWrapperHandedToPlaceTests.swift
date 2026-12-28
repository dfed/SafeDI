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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A public mock publishes a place, and hands the builder of that place the values beside it. Where a `@Sendable` function
/// builds the type with the place, one of those values can be a `LazilyInstantiated` from outside the function. The builder
/// may never read it, so SafeDI writes the capture, as 2.4.6 did, and Swift decides: it warns in the Swift 5 language mode.
struct SafeDIToolMockWrapperHandedToPlaceTests: ~Copyable {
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

	/// `Page` leaves `gate` open, and `Panel` opens `Page` again through a `SendableInstantiator`, beside its own `token`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEveryRoundOfLoop_whenSendableBuilderHandsLazyValueToPlaceNoTypeFills(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: [ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: Self.pageInLoop(reversed: reversed), compilerSettings: VerificationCompilerSettings(swiftLanguageMode: "5"))],
			showing: """
			let twin = Twin(token: nil)
			let firstPage = Page.mock(engineBuilder: { Engine(name: "plain") }, engineSendableBuilder: { Engine(name: "Sendable") }, twin: twin)
			let firstPanel = firstPage.panelBuilder.instantiate()
			let secondPage = firstPanel.pageBuilder.instantiate()
			let secondPanel = secondPage.panelBuilder.instantiate()
			let thirdPage = secondPanel.pageBuilder.instantiate()
			print(firstPage.gate.name, firstPanel.engine.name, secondPage.gate.name, secondPanel.engine.name, thirdPage.gate.name)
			print(firstPanel.twin === twin, secondPanel.twin === twin)
			print(firstPanel.token.instance === firstPanel.token.instance, firstPanel.token.instance === secondPanel.token.instance)
			""",
			printed: """
			plain Sendable Sendable Sendable Sendable
			true true
			true false
			""",
			// Swift 5 warns about the capture, as it did about 2.4.6’s code.
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
	}

	/// `App`’s `Motor` fills the place that `Kit`’s `Page` leaves open beneath its `SendableInstantiator`, and reads nothing.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsPlaceBeneathSendableBuilder_whenFillerOfOtherModuleDoesNotReceiveLazyValue(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(tokenWrapper: "LazilyInstantiated", isTokenReceived: false, reversed: reversed, swiftLanguageMode: "5"),
			showing: """
			let page = Home.mock().page
			walk.show("gate", page.roomBuilder.instantiate().gate)
			""",
			printed: """
			gate = Motor#1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// The builder of `Motor` really reads the value there, so `App`’s mock names it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsCaptureErrorThatNamesReceiver_whenFillerOfOtherModuleReceivesLazyValue(reversed: Bool) async {
		await assertThrowsMultiModuleError(
			inModule: "App",
			diagnostics: { fixtures in
				"""
				\(fixtures["App"]!["Motor.swift"]):5:5: error: @Received property `token: LazilyInstantiated<Token>?` cannot be received inside a `@Sendable` function in chain: Home -> Page -> Room -> Motor. SafeDI builds `roomBuilder: SendableInstantiator<Room>` on `Page` in a `@Sendable` function, which cannot capture `token: LazilyInstantiated<Token>` on `Page`, because `LazilyInstantiated<Token>` is not `Sendable`. Declare `token` on `Page`, and this property, as `SendableLazilyInstantiated<Token>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Token`, to be `Sendable`.
				\(fixtures["Kit"]!["Page.swift"]):\(reversed ? 8 : 9):5: note: `token: LazilyInstantiated<Token>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(tokenWrapper: "LazilyInstantiated", isTokenReceived: true, reversed: reversed),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// What that error suggests: a `Sendable` wrapper can be captured, in Swift 6 too, and `Motor` gets the one `Page` holds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillerThePagesLazyValue_whenFillerOfOtherModuleReceivesSendableLazyValue(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(tokenWrapper: "SendableLazilyInstantiated", isTokenReceived: true, reversed: reversed),
			showing: """
			let page = Home.mock().page
			let motor = page.roomBuilder.instantiate().gate as! Motor
			print(motor.token?.instance === page.token.instance)
			""",
			printed: """
			true
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// Nothing builds `Engine`, so both types that instantiate its wrapper take one from the test, `Room` in a `@Sendable`
	/// function. Nobody receives the wrapper, and `mock()` takes it as a closure that the function can call.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesWrapperForEachInstantiatingType_whenNothingBuildsTypeOfWrapperInsideAndOutsideSendableBuilder(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: [ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				public final class Engine: Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Page: Instantiable, @unchecked Sendable {
				\(Self.declaration(of: [("@Instantiated", "engine", "LazilyInstantiated<Engine>"), ("@Instantiated", "roomBuilder", "SendableInstantiator<Room>")], reversed: reversed))
				}
				""",
				"""
				@Instantiable
				public final class Room: Instantiable, @unchecked Sendable {
				    public init(engine: LazilyInstantiated<Engine>) {
				        self.engine = engine
				    }

				    @Instantiated public let engine: LazilyInstantiated<Engine>
				}
				""",
			])],
			showing: """
			let page = Page.mock(engine: LazilyInstantiated { Engine() })
			let firstRoom = page.roomBuilder.instantiate()
			let secondRoom = page.roomBuilder.instantiate()
			print(page.engine.instance === page.engine.instance, firstRoom.engine.instance === firstRoom.engine.instance)
			print(page.engine.instance === firstRoom.engine.instance, firstRoom.engine.instance === secondRoom.engine.instance)
			""",
			printed: """
			true true
			false false
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func declaration(of properties: [(attribute: String, label: String, type: String)], reversed: Bool) -> String {
		let properties = reversed ? properties.reversed() : properties
		return """
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		"""
	}

	private static func pageInLoop(reversed: Bool) -> [String] {
		[
			"""
			public final class Engine: Sendable {
			    public init(name: String) {
			        self.name = name
			    }

			    public let name: String
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Twin: Instantiable, @unchecked Sendable {
			    public init(token: LazilyInstantiated<Token>?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) public let token: LazilyInstantiated<Token>?
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class Page: Instantiable, @unchecked Sendable {
			\(declaration(of: [("@Instantiated", "gate", "Engine"), ("@Instantiated", "panelBuilder", "Instantiator<Panel>")], reversed: reversed))
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable, @unchecked Sendable {
			\(declaration(of: [
				("@Instantiated", "engine", "Engine"),
				("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
				("@Instantiated", "token", "LazilyInstantiated<Token>"),
				("@Received", "twin", "Twin"),
			], reversed: reversed))
			}
			""",
		]
	}

	private static func modules(tokenWrapper: String, isTokenReceived: Bool, reversed: Bool, swiftLanguageMode: String = "6") -> [ModuleFixture] {
		let compilerSettings = VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)
		return [
			ModuleFixture(
				name: "Kit",
				packageName: "Shop",
				swiftFileContent: [
					"""
					@Instantiable
					public final class Token: Instantiable, Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable(generateMock: .public)
					public final class Page: Instantiable, @unchecked Sendable {
					\(declaration(of: [("@Instantiated", "roomBuilder", "SendableInstantiator<Room>"), ("@Instantiated", "token", "\(tokenWrapper)<Token>")], reversed: reversed))
					}
					""",
					"""
					@Instantiable
					public final class Room: Instantiable, @unchecked Sendable {
					    public init(gate: any Gate) {
					        self.gate = gate
					    }

					    @Instantiated public let gate: any Gate
					}
					""",
				],
				swiftFileContentByFilePath: ["Gate.swift": "public protocol Gate: AnyObject, Sendable {}"],
				compilerSettings: compilerSettings,
			),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: [
					isTokenReceived ? """
					import Kit

					@Instantiable(fulfillingAdditionalTypes: [(any Gate).self])
					public final class Motor: Instantiable, Gate, @unchecked Sendable {
					    @Received(onlyIfAvailable: true) public let token: \(tokenWrapper)<Token>?

					    public init(token: \(tokenWrapper)<Token>?) {
					        self.token = token
					    }
					}
					""" : """
					import Kit

					@Instantiable(fulfillingAdditionalTypes: [(any Gate).self])
					public final class Motor: Instantiable, Gate, Sendable {
					    public init() {}
					}
					""",
					"""
					import Kit

					@Instantiable(generateMock: true)
					public final class Home: Instantiable, @unchecked Sendable {
					    public init(page: Page) {
					        self.page = page
					    }

					    @Instantiated public let page: Page
					}
					""",
				],
				dependencies: ["Kit"],
				compilerSettings: compilerSettings,
			),
		]
	}
}
