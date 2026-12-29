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

	/// `Kit`’s `Page` leaves `gate` open, and `Panel` opens it again inside a `@Sendable` function, beside its own `token`. `Motor`
	/// fills the place there and receives that `token`, so `App`’s mock names `Motor`, not `Kit`’s, which only hands it on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsCaptureErrorThatNamesReceiver_whenFillerReceivesLazyValueOfTypeInLoopOfOtherModule(reversed: Bool) async {
		await assertThrowsMultiModuleError(
			inModule: "App",
			diagnostics: { fixtures in
				"""
				\(fixtures["App"]!["Motor.swift"]):5:5: error: @Received property `token: LazilyInstantiated<Token>?` cannot be received inside a `@Sendable` function in chain: Home -> Page -> Panel -> Page -> Motor. SafeDI builds `pageBuilder: SendableInstantiator<Page>` on `Panel` in a `@Sendable` function, which cannot capture `token: LazilyInstantiated<Token>` on `Panel`, because `LazilyInstantiated<Token>` is not `Sendable`. Declare `token` on `Panel`, and this property, as `SendableLazilyInstantiated<Token>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Token`, to be `Sendable`.
				\(fixtures["Kit"]!["Panel.swift"]):\(reversed ? 11 : 9):5: note: `token: LazilyInstantiated<Token>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modulesWithLoop(isPageInitializerPublic: true, isTokenReceived: true, reversed: reversed),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// Where `App` cannot see `Page`’s initializer, its mock calls `Kit`’s and takes the builders of the place from the test,
	/// so nothing in `App` receives `token` and the same app builds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesBuildersOfPlaceFromTest_whenOtherModuleCannotSeeInitializerOfTypeInLoop(reversed: Bool) async throws {
		var files = [URL]()
		try await withKnownIssue("The run that reads the stored plan of `Kit`’s mock finds an error in `Motor`, which the mock never builds, and the run that computes everything again finds none: `App` is generated twice.") {
			try await expectReleasedValues(
				of: Self.modulesWithLoop(isPageInitializerPublic: false, isTokenReceived: true, reversed: reversed),
				showing: """
				final class Given: Gate {
				    init(name: String) {
				        self.name = name
				    }

				    let name: String
				}
				let home = Home.mock(gateBuilder: { Given(name: "plain") }, gateSendableBuilder: { Given(name: "Sendable") })
				let firstPanel = home.page.panelBuilder.instantiate()
				let secondPage = firstPanel.pageBuilder.instantiate()
				let secondPanel = secondPage.panelBuilder.instantiate()
				let thirdPage = secondPanel.pageBuilder.instantiate()
				print([home.page, secondPage, thirdPage].map { ($0.gate as! Given).name })
				print(secondPage.gate === thirdPage.gate, firstPanel.twin === home.twin, secondPanel.twin === home.twin)
				print(firstPanel.token.instance === secondPanel.token.instance)
				""",
				printed: """
				["plain", "Sendable", "Sendable"]
				false true true
				false
				""",
				// Swift 5 warns about the capture in `Kit`, as it did about 2.4.6’s code.
				compileVerification: .skipped,
				filesToDelete: &files,
			)
		} matching: { issue in
			issue.comments.contains { $0.rawValue.hasPrefix("With the stored blocks it read, the run of module App threw") }
		}
		filesToDelete += files
	}

	/// The same loop with a `Motor` that receives nothing: each `Page` has a `Motor` of its own, and each `Panel` a `token`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsPlaceInEveryRoundOfLoopOfOtherModule_whenFillerDoesNotReceiveLazyValue(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modulesWithLoop(isPageInitializerPublic: true, isTokenReceived: false, reversed: reversed),
			showing: """
			let home = Home.mock()
			let firstPanel = home.page.panelBuilder.instantiate()
			let secondPage = firstPanel.pageBuilder.instantiate()
			let secondPanel = secondPage.panelBuilder.instantiate()
			let thirdPage = secondPanel.pageBuilder.instantiate()
			print([home.page, secondPage, thirdPage].map { $0.gate is Motor })
			print(home.page.gate === secondPage.gate, secondPage.gate === thirdPage.gate)
			print(firstPanel.twin === home.twin, secondPanel.twin === home.twin)
			print(firstPanel.token.instance === firstPanel.token.instance, firstPanel.token.instance === secondPanel.token.instance)
			""",
			printed: """
			[true, true, true]
			false false
			true true
			true false
			""",
			// Swift 5 warns about the capture in `Kit`, as it did about 2.4.6’s code.
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
	}

	/// What generated code of another module would read there: the place gets the `token` of the `Panel` around it, or `nil`
	/// for the first `Page`, which has none.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPlaceTheLazyValueOfNearestType_whenLoopOpensPlaceInsideSendableFunction(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modulesWithLoop(isPageInitializerPublic: true, isTokenReceived: false, reversed: reversed),
			showing: """
			final class Given: Gate, @unchecked Sendable {
			    init(token: LazilyInstantiated<Token>?) {
			        self.token = token
			    }

			    let token: LazilyInstantiated<Token>?
			}
			let firstPage = Page.__safeDI_mock(
			    gateBuilder: .init(gate: { Given(token: $0.token) }),
			    gateSendableBuilder: .init(panelBuilder_Sendable: { _ in .init(pageBuilder: { _ in .init(gate: { Given(token: $0.token) }) }) })
			)
			let firstPanel = firstPage.panelBuilder.instantiate()
			let secondPage = firstPanel.pageBuilder.instantiate()
			let secondPanel = secondPage.panelBuilder.instantiate()
			let thirdPage = secondPanel.pageBuilder.instantiate()
			print((firstPage.gate as! Given).token == nil)
			print((secondPage.gate as! Given).token?.instance === firstPanel.token.instance)
			print((thirdPage.gate as! Given).token?.instance === secondPanel.token.instance)
			""",
			printed: """
			true
			true
			true
			""",
			// Swift 5 warns about the capture in `Kit`, as it did about 2.4.6’s code.
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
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

	/// `Twin` receives `token`, so `Page`’s mock binds the label at its root, too.
	private static func modulesWithLoop(isPageInitializerPublic: Bool, isTokenReceived: Bool, reversed: Bool) -> [ModuleFixture] {
		let compilerSettings = VerificationCompilerSettings(swiftLanguageMode: "5")
		let page = declaration(of: [("@Instantiated", "gate", "any Gate"), ("@Instantiated", "panelBuilder", "Instantiator<Panel>")], reversed: reversed)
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
					\(isPageInitializerPublic ? page : page.replacingOccurrences(of: "public init", with: "init"))
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					\(declaration(of: [
						("@Instantiated", "token", "LazilyInstantiated<Token>"),
						("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
						("@Received", "twin", "Twin"),
					], reversed: reversed))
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
					motor(tokenWrapper: isTokenReceived ? "LazilyInstantiated" : nil),
					"""
					import Kit

					@Instantiable(generateMock: true)
					public final class Home: Instantiable, @unchecked Sendable {
					\(declaration(of: [("@Instantiated", "page", "Page"), ("@Instantiated", "twin", "Twin")], reversed: reversed))
					}
					""",
				],
				dependencies: ["Kit"],
				compilerSettings: compilerSettings,
			),
		]
	}

	private static func motor(tokenWrapper: String?) -> String {
		if let tokenWrapper {
			"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [(any Gate).self])
			public final class Motor: Instantiable, Gate, @unchecked Sendable {
			    @Received(onlyIfAvailable: true) public let token: \(tokenWrapper)<Token>?

			    public init(token: \(tokenWrapper)<Token>?) {
			        self.token = token
			    }
			}
			"""
		} else {
			"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [(any Gate).self])
			public final class Motor: Instantiable, Gate, Sendable {
			    public init() {}
			}
			"""
		}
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
					motor(tokenWrapper: isTokenReceived ? tokenWrapper : nil),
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
