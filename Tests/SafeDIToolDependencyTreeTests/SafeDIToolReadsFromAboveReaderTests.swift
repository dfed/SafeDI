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

/// What else than the generated code depends on what a type reads from above and on the order its parent builds it in:
/// the DOT graph of the roots, which lists each type’s children in that order, and the capture error.
struct SafeDIToolReadsFromAboveReaderTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	mutating func run_drawsReadInstanceBeforeItsReader_whenReaderIsDeclaredFirst() async throws {
		#expect(try await dotTree(of: UnrolledProductionTree("App", """
		Root = + x: X; + child: Child
		Child = + a: A; + x: X
		A = -? x: X
		X
		""")) == """
		graph SafeDI {
		    ranksep=2
		    AppRoot -- "x: AppX"
		    AppRoot -- "child: AppChild"
		    "child: AppChild" -- "x: AppX"
		    "child: AppChild" -- "a: AppA"
		}
		""")
	}

	@Test
	mutating func run_drawsEachBuilderOnce_whenTwoBuildersBuildTypesThatReadTheOther() async throws {
		#expect(try await dotTree(of: UnrolledProductionTree("App", """
		Root = + aBuilder: Instantiator<A>; + bBuilder: Instantiator<B>; + c: C
		A = - bBuilder: Instantiator<B>
		B = - aBuilder: Instantiator<A>
		C = - bBuilder: Instantiator<B>
		""")) == """
		graph SafeDI {
		    ranksep=2
		    AppRoot -- "aBuilder: Instantiator<AppA>"
		    AppRoot -- "bBuilder: Instantiator<AppB>"
		    AppRoot -- "c: AppC"
		}
		""")
	}

	@Test(arguments: [false, true])
	mutating func run_drawsInstanceDeclaredLaterFirst_whenTwoReadEachOtherOnlyIfAvailable(reversesProperties: Bool) async throws {
		let (earlier, later) = reversesProperties ? ("second: AppSecond", "first: AppFirst") : ("first: AppFirst", "second: AppSecond")
		#expect(try await dotTree(of: UnrolledProductionTree("App", """
		Root = + first: First; + second: Second
		First = -? second: Second
		Second = -? first: First
		""", reversesProperties: reversesProperties)) == """
		graph SafeDI {
		    ranksep=2
		    AppRoot -- "\(later)"
		    AppRoot -- "\(earlier)"
		}
		""")
	}

	@Test(arguments: [false, true])
	mutating func run_drawsRootTheGeneratorRefuses_whenTypeIsReachedAgainThroughPropertyOnlyIfAvailable(reversesProperties: Bool) async throws {
		// The root is refused until each type’s reads from above are settled once per module.
		await withKnownIssue {
			let dotTree = try await dotTree(of: UnrolledProductionTree("App", """
			Main = + screen: Screen
			Screen = + gateway: any Gateway = PebbleGateway
			PebbleGateway = + driftBuilder: Instantiator<Drift>
			Drift = + router: any Routing = Router
			Router = -? loadedScreen: Screen; - driftBuilder: Instantiator<Drift>; + loader: Loader
			Loader = +? loadedScreen: Screen
			""", reversesProperties: reversesProperties))
			#expect(dotTree == """
			graph SafeDI {
			    ranksep=2
			    AppMain -- "screen: AppScreen"
			    "screen: AppScreen" -- "gateway: any AppGateway"
			    "gateway: any AppGateway" -- "driftBuilder: Instantiator<AppDrift>"
			    "driftBuilder: Instantiator<AppDrift>" -- "router: any AppRouting"
			    "router: any AppRouting" -- "loader: AppLoader"
			    "loader: AppLoader" -- "loadedScreen: AppScreen?"
			    "loadedScreen: AppScreen?" -- "gateway: any AppGateway"
			}
			""")
		}
	}

	@Test
	mutating func run_throwsCaptureErrorOfSendableCopy_whenPlainBuilderBuildsTheSameTypeBesideIt() async throws {
		await assertThrowsError(
			diagnostics: { fixtures in """
			\(fixtures["Copy.swift"]):7:5: error: @Received property `token: LazilyInstantiated<Token>` cannot be received inside a `@Sendable` function in chain: Root -> Middle -> Copy. SafeDI builds `sendableCopyBuilder: SendableInstantiator<Copy>` on `Middle` in a `@Sendable` function, which cannot capture `token: LazilyInstantiated<Token>` on `Root`, because `LazilyInstantiated<Token>` is not `Sendable`. Declare `token` on `Root`, and this property, as `SendableLazilyInstantiated<Token>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Token`, to be `Sendable`.
			\(fixtures["Root.swift"]):8:5: note: `token: LazilyInstantiated<Token>` is declared here
			""" },
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(token: LazilyInstantiated<Token>, middle: Middle) {
					        self.token = token
					        self.middle = middle
					    }

					    @Instantiated let token: LazilyInstantiated<Token>
					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(copyBuilder: Instantiator<Copy>, sendableCopyBuilder: SendableInstantiator<Copy>) {
					        self.copyBuilder = copyBuilder
					        self.sendableCopyBuilder = sendableCopyBuilder
					    }

					    @Instantiated let copyBuilder: Instantiator<Copy>
					    @Instantiated let sendableCopyBuilder: SendableInstantiator<Copy>
					}
					""",
					"""
					@Instantiable
					public final class Copy: Instantiable {
					    public init(token: LazilyInstantiated<Token>) {
					        self.token = token
					    }

					    @Received let token: LazilyInstantiated<Token>
					}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private mutating func dotTree(of tree: UnrolledProductionTree) async throws -> String {
		try #require(try await executeSafeDIToolTest(
			swiftFileContent: ["public enum AppCounter {\n    nonisolated(unsafe) static var count = 0\n    static func next() -> Int { count += 1; return count }\n}\n\n" + tree.fixture],
			buildDOTFileOutput: true,
			filesToDelete: &filesToDelete,
		).dotTree)
	}
}
