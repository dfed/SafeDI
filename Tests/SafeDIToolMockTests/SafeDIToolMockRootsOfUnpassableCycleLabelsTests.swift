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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// A lazy cycle hands each function it closes on one value of a label, so a mock whose tree receives the label there in
/// forms one value cannot carry is reported. Whether it does depends on the type the mock enters the cycle by, and is
/// found without building the tree or the world of any mock that is fine (`MockRootsOfUnpassableCycleLabels`).
struct SafeDIToolMockRootsOfUnpassableCycleLabelsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: CycleEntry.allCases)
	mutating func mock_reportsLabelOneValueCannotCarry_whenOneOfTwoMocksReachesEditorAgainBeneathScreen(entry: CycleEntry) async {
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Reader.swift"]):5:5: error: @Received property `tag: Tag` is received in chain: Editor -> Reader. A dependency cycle builds `Editor` again beneath `Screen`, which declares `tag: LazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Editor` one value of `tag`. `Editor` and the types it builds receive `tag` as `tag: LazilyInstantiated<Tag>?` and `tag: Tag`, which one value cannot carry together. Receive `tag: LazilyInstantiated<Tag>?` and `tag: Tag` under different labels to fix.
			\(fixtures["Screen.swift"]):8:5: note: `tag: LazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.cycle(isScreenMocked: entry == .mockedScreen) + [Self.home(0, building: "Editor"), Self.home(1, building: entry == .screen ? "Screen" : "Editor")],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The mocks enter the cycle by `Editor`, above `Screen`, so each builds the `tag` its `Editor` reads itself and nothing is
	/// reported. Only the cycle's own types say that a value might be handed on in two forms. Each mock names its builder
	/// differently, so each enters the cycle from a declaration of its own.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_solvesCycleOnceForAllMocks_whenEveryMockEntersItByEditor() async throws {
		var counts = [Int]()
		for size in [16, 32, 64] {
			let totals = GenerationWorkTotals()
			let output = try await GenerationWork.$observer.withValue(totals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: Self.cycle(isScreenMocked: false) + (0..<size).map { Self.home($0, building: "Editor", label: "child\($0)Builder") },
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: size > 16,
				)
			}
			#expect(output.mockFiles.count == size)
			let elementCounts = Dictionary(totals.recorded.map { ($0.step, $0.elementCount) }, uniquingKeysWith: +)
			#expect(elementCounts[.askingMockRootWorld, default: 0] == 0)
			#expect(elementCounts[.buildingMockRootWorld, default: 0] == 0)
			counts.append(elementCounts[.workingOutMockParameters, default: 0])
		}
		#expect(counts[0] > 0)
		#expect(counts[1] <= 2 * counts[0], "\(counts)")
		#expect(counts[2] <= 2 * counts[1], "\(counts)")
	}

	// MARK: Private

	/// Where a mock enters the cycle so that `Editor` is built again beneath the `tag` that `Screen` declares.
	enum CycleEntry: CaseIterable {
		/// One mock builds `Screen`.
		case screen
		/// `Screen` is mocked itself, which builds `Editor`, `Screen` again and `Editor` again.
		case mockedScreen
	}

	private var filesToDelete: [URL]

	/// `Screen` declares `tag` and builds `Editor`, which builds `Screen` again and whose children receive `tag` in two
	/// forms.
	private static func cycle(isScreenMocked: Bool) -> [String] {
		[
			"""
			@Instantiable\(isScreenMocked ? "(generateMock: true)" : "")
			public final class Screen: Instantiable {
			    public init(tag: LazilyInstantiated<Tag>, editorBuilder: Instantiator<Editor>) {
			        self.tag = tag
			        self.editorBuilder = editorBuilder
			    }

			    @Instantiated let tag: LazilyInstantiated<Tag>
			    @Instantiated let editorBuilder: Instantiator<Editor>
			}
			""",
			"""
			@Instantiable
			public final class Editor: Instantiable {
			    public init(reader: Reader, other: Other, screenBuilder: Instantiator<Screen>) {
			        self.reader = reader
			        self.other = other
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let other: Other
			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(tag: Tag) { self.tag = tag }

			    @Received let tag: Tag
			}
			""",
			"""
			@Instantiable
			public final class Other: Instantiable {
			    public init(tag: LazilyInstantiated<Tag>?) { self.tag = tag }

			    @Received(onlyIfAvailable: true) let tag: LazilyInstantiated<Tag>?
			}
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	private static func home(_ index: Int, building child: String, label: String = "childBuilder") -> String {
		"""
		@Instantiable(generateMock: true)
		public final class Home\(index): Instantiable {
		    public init(\(label): Instantiator<\(child)>) { self.\(label) = \(label) }

		    @Instantiated let \(label): Instantiator<\(child)>
		}
		"""
	}
}
