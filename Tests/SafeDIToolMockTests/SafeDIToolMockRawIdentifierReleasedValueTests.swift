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

/// Labels that only backticks allow, such as `` `a.b` ``, in the code of a mock: each value passed to `mock()` reaches its reader.
struct SafeDIToolMockRawIdentifierReleasedValueTests: ~Copyable {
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

	/// The last lines pass a value that nothing opens or reads, which a release build may only let go with the mock that holds it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: MockBuild.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOnEachPassedLazyValue_whenLabelsHoldDotsOrOtherCharactersThatNeedBackticks(build: MockBuild, reversed: Bool) async throws {
		let wrapper = build.wrapper
		let labels = ["`a.b`", "`2.4`", "`a.b.c`", "`self.x`", "`a-b`", "`a:b`", "`1a`", "`😀`"]
		let ordered = reversed ? Array(labels.reversed()) : labels
		try await expectReleasedValues(
			of: [
				"""
				@Instantiable
				public final class Mark: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(\(ordered.map { "\($0): \(wrapper)<Mark>?" }.joined(separator: ", "))) {
				\(ordered.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
				    }
				\(ordered.map { "    @Received(onlyIfAvailable: true) public let \($0): \(wrapper)<Mark>?" }.joined(separator: "\n"))
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }
				    @Instantiated public let reader: Reader
				}
				""",
			],
			optimized: build.isOptimized,
			showing: """
			\(labels.enumerated().map { "let mark\($0.offset) = Mark()" }.joined(separator: "\n"))
			let reader = Screen.mock(safeDIOverrides: .init(\(labels.enumerated().sorted { $0.element < $1.element }.map { "\($0.element): mark\($0.offset)" }.joined(separator: ", ")))).reader
			walk.show("passed", [\(labels.enumerated().map { "reader.\($0.element)?.instance === mark\($0.offset)" }.joined(separator: ", "))])
			let empty = Screen.mock().reader
			walk.show("left out", [\(labels.map { "empty.\($0) == nil" }.joined(separator: ", "))])
			var unread: Mark? = Mark()
			weak var watched = unread
			let holder = Screen.mock(safeDIOverrides: .init(`a.b`: unread))
			unread = nil
			withExtendedLifetime(holder) { walk.show("kept", watched != nil) }
			""",
			printed: """
			passed = \([Bool](repeating: true, count: labels.count))
			left out = \([Bool](repeating: true, count: labels.count))
			kept = true
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// Each mock takes one label alone, so that a label that is read wrongly can't be hidden by the others.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOnPassedLazyValue_whenItsLabelIsTheOnlyOne() async throws {
		let labels = ["`a.b`", "`2.4`", "`a.b.c`", "`self.x`", "`.a`", "`b.`", "`a-b`", "`a:b`", "`1a`", "`😀`"]
		try await expectReleasedValues(
			of: [
				"""
				@Instantiable
				public final class Mark: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				""",
			] + labels.enumerated().flatMap { number, label in
				[
					"""
					@Instantiable
					public final class Reader\(number): Instantiable {
					    public init(\(label): LazilyInstantiated<Mark>?) {
					        self.\(label) = \(label)
					    }
					    @Received(onlyIfAvailable: true) public let \(label): LazilyInstantiated<Mark>?
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen\(number): Instantiable {
					    public init(reader: Reader\(number)) {
					        self.reader = reader
					    }
					    @Instantiated public let reader: Reader\(number)
					}
					""",
				]
			},
			showing: """
			let mark = Mark()
			\(labels.enumerated().map { "walk.show(\"passed \($0.offset)\", Screen\($0.offset).mock(safeDIOverrides: .init(\($0.element): mark)).reader.\($0.element)?.instance === mark)" }.joined(separator: "\n"))
			\(labels.enumerated().map { "walk.show(\"left out \($0.offset)\", Screen\($0.offset).mock().reader.\($0.element) == nil)" }.joined(separator: "\n"))
			""",
			printed: """
			\(labels.indices.map { "passed \($0) = true" }.joined(separator: "\n"))
			\(labels.indices.map { "left out \($0) = true" }.joined(separator: "\n"))
			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsPassedValueBeforeItsLazyWrapper_whenLabelHoldsDot() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Mark: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(`a.b`: LazilyInstantiated<Mark>?) {
				        self.`a.b` = `a.b`
				    }
				    @Received(onlyIfAvailable: true) public let `a.b`: LazilyInstantiated<Mark>?
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }
				    @Instantiated public let reader: Reader
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            reader: ((LazilyInstantiated<Mark>?) -> Reader)? = nil,
		            `a.b`: Mark? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader
		            )
		            self.`a.b` = `a.b`
		        }

		        var reader: ((LazilyInstantiated<Mark>?) -> Reader)? { __safeDI_storage.reader }
		        let `a.b`: Mark?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: ((LazilyInstantiated<Mark>?) -> Reader)?
		            ) {
		                self.reader = reader
		            }

		            let reader: ((LazilyInstantiated<Mark>?) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let `a.b`: Mark? = safeDIOverrides.`a.b`
		        let `a.b_lazilyInstantiated` = `a.b`.map { instance in LazilyInstantiated<Mark> { instance } }
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(`a.b_lazilyInstantiated`) } else { Reader(`a.b`: `a.b_lazilyInstantiated`) }
		        return Screen(reader: reader)
		    }
		}
		#endif
		""")
	}

	/// How the reader's wrapper is spelled, and how the app is compiled.
	enum MockBuild: CaseIterable {
		case debugWithLazyValue
		case debugWithSendableLazyValue
		case releaseWithLazyValue
		case releaseWithSendableLazyValue

		var wrapper: String {
			switch self {
			case .debugWithLazyValue, .releaseWithLazyValue: "LazilyInstantiated"
			case .debugWithSendableLazyValue, .releaseWithSendableLazyValue: "SendableLazilyInstantiated"
			}
		}

		var isOptimized: Bool {
			switch self {
			case .debugWithLazyValue, .debugWithSendableLazyValue: false
			case .releaseWithLazyValue, .releaseWithSendableLazyValue: true
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
