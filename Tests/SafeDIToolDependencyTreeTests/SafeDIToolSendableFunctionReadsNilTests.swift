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
@testable import SafeDIToolTestSupport

/// A property that nothing provides is `nil`, also where a `Sendable` builder’s function reads it. That function writes `nil`
/// itself: were it to capture the property, the property’s type would have to be `Sendable`.
///
/// Each test compiles its graph in the Swift 6 language mode, which refuses such a capture.
struct SafeDIToolSendableFunctionReadsNilTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNilInSendableBuildersFunction_whenNothingProvidesItsParentsClosure() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.hook,
				"""
				@Instantiable(isRoot: true)
				public final class Shelf: Instantiable {
				    public init(onTap: (() -> Void)?, hookBuilder: SendableInstantiator<Hook>) {
				        self.onTap = onTap
				        self.hookBuilder = hookBuilder
				    }
				    @Instantiated(onlyIfAvailable: true) let onTap: (() -> Void)?
				    @Instantiated let hookBuilder: SendableInstantiator<Hook>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Shelf+SafeDI.swift": generatedFileHeader + """
			extension Shelf {
			    public convenience init() {
			        let onTap: (() -> Void)? = nil
			        @Sendable nonisolated func __safeDI_hookBuilder() -> Hook {
			            Hook(onTap: nil)
			        }
			        let hookBuilder = SendableInstantiator<Hook>(__safeDI_hookBuilder)
			        self.init(onTap: onTap, hookBuilder: hookBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNilInSendableBuildersFunction_whenPlainFunctionBetweenHandsTheClosureOn() async throws {
		// `Tray`’s function isn’t `@Sendable`, and `Hook`’s function would capture what `Tray`’s takes.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				Self.hook,
				"""
				@Instantiable
				public final class Tray: Instantiable {
				    public init(hookBuilder: SendableInstantiator<Hook>) {
				        self.hookBuilder = hookBuilder
				    }
				    @Instantiated let hookBuilder: SendableInstantiator<Hook>
				}
				""",
				"""
				@Instantiable(isRoot: true)
				public final class Shelf: Instantiable {
				    public init(onTap: (() -> Void)?, tray: Tray) {
				        self.onTap = onTap
				        self.tray = tray
				    }
				    @Instantiated(onlyIfAvailable: true) let onTap: (() -> Void)?
				    @Instantiated let tray: Tray
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Shelf+SafeDI.swift": generatedFileHeader + """
			extension Shelf {
			    public convenience init() {
			        let onTap: (() -> Void)? = nil
			        @Sendable nonisolated func __safeDI_hookBuilder() -> Hook {
			            Hook(onTap: nil)
			        }
			        func __safeDI_tray() -> Tray {
			            let hookBuilder = SendableInstantiator<Hook>(__safeDI_hookBuilder)
			            return Tray(hookBuilder: hookBuilder)
			        }
			        let tray: Tray = __safeDI_tray()
			        self.init(onTap: onTap, tray: tray)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachCallsValue_whenAnotherParentIsForwardedTheClosureOfTheSendableBuildersType() async throws {
		// `Screen` forwards a closure, which its hooks get, and `Shelf` has none.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Hook: Instantiable {
				    public init(onTap: (@Sendable () -> Void)?) {
				        self.onTap = onTap
				    }
				    @Received(onlyIfAvailable: true) let onTap: (@Sendable () -> Void)?
				}
				""",
				"""
				@Instantiable
				public final class Screen: Instantiable {
				    public init(onTap: (@Sendable () -> Void)?, hookBuilder: SendableInstantiator<Hook>) {
				        self.onTap = onTap
				        self.hookBuilder = hookBuilder
				    }
				    @Forwarded let onTap: (@Sendable () -> Void)?
				    @Instantiated let hookBuilder: SendableInstantiator<Hook>
				}
				""",
				"""
				@Instantiable
				public final class Shelf: Instantiable {
				    public init(onTap: (@Sendable () -> Void)?, hookBuilder: SendableInstantiator<Hook>) {
				        self.onTap = onTap
				        self.hookBuilder = hookBuilder
				    }
				    @Instantiated(onlyIfAvailable: true) let onTap: (@Sendable () -> Void)?
				    @Instantiated let hookBuilder: SendableInstantiator<Hook>
				}
				""",
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>, shelf: Shelf) {
				        self.screenBuilder = screenBuilder
				        self.shelf = shelf
				    }
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    @Instantiated let shelf: Shelf
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_hookBuilder(onTap: (@Sendable () -> Void)?) -> Hook {
			            Hook(onTap: onTap)
			        }
			        func __safeDI_screenBuilder(onTap: (@Sendable () -> Void)?) -> Screen {
			            let hookBuilder = SendableInstantiator<Hook> {
			                __safeDI_hookBuilder(onTap: onTap)
			            }
			            return Screen(onTap: onTap, hookBuilder: hookBuilder)
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder(onTap: $0)
			        }
			        func __safeDI_shelf() -> Shelf {
			            let onTap: (@Sendable () -> Void)? = nil
			            let hookBuilder = SendableInstantiator<Hook> {
			                __safeDI_hookBuilder(onTap: nil)
			            }
			            return Shelf(onTap: onTap, hookBuilder: hookBuilder)
			        }
			        let shelf: Shelf = __safeDI_shelf()
			        self.init(screenBuilder: screenBuilder, shelf: shelf)
			    }
			}
			""",
		])
	}

	// MARK: Private

	private static let hook = """
	@Instantiable
	public final class Hook: Instantiable {
	    public init(onTap: (() -> Void)?) {
	        self.onTap = onTap
	    }
	    @Received(onlyIfAvailable: true) let onTap: (() -> Void)?
	}
	"""

	private var filesToDelete: [URL]
}
