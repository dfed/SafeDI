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

import Testing
@testable import SafeDIToolTestSupport

struct GraphFuzzerOfferedParametersTests {
	@Test
	func parametersByEntry_holdsMocksInitializersAndTheTypesAPersonPasses_whenGeneratedCodeDeclaresThem() {
		let offered = GraphFuzzerOfferedParameters(generatedFiles: ["Home+SafeDI.swift": """
		extension Home {
		    public struct SafeDIOverrides {
		        public init(leafBuilder: (() -> Leaf)? = nil) {}
		    }

		    public static func mock(name: String, safeDIOverrides: SafeDIOverrides = .init()) -> Home {}

		    public convenience init() {}
		}
		"""])
		#expect(offered.parametersByEntry == [
			"Home.SafeDIOverrides.init": [[.init(label: "leafBuilder", type: "(() -> Leaf)?", hasDefault: true)]],
			"Home.mock": [[
				.init(label: "name", type: "String", hasDefault: false),
				.init(label: "safeDIOverrides", type: "SafeDIOverrides", hasDefault: true),
			]],
			"Home.init": [[]],
		])
	}

	@Test
	func parametersByEntry_leavesOutWhatOnlyGeneratedCodeCalls_whenGeneratedCodeDeclaresIt() {
		let offered = GraphFuzzerOfferedParameters(generatedFiles: ["Home+SafeDI.swift": """
		extension Home {
		    public enum SafeDIMockScope_Home {
		        public struct __safeDI_Builder<__safeDI_Built> {
		            public init(leaf: @escaping () -> __safeDI_Built) {}
		        }
		    }

		    public static func __safeDI_mock(leafBuilder: SafeDIMockScope_Home.__safeDI_Builder<Leaf>) -> Home {}

		    public convenience init(__safeDI_leafBuilder: @escaping () -> Leaf) {}
		}
		"""])
		#expect(offered.parametersByEntry == [:])
	}

	@Test(arguments: [
		("public static func mock() -> Home {}", ["Home.mock no longer takes `name`", "Home.mock no longer takes `count`"]),
		("public static func mock(name: String) -> Home {}", ["Home.mock no longer takes `count`"]),
		("public static func mock(name: String?, count: Int = 1) -> Home {}", ["Home.mock takes `name` as `String?`, not `String`"]),
		("public static func mock(name: String, count: Int) -> Home {}", ["Home.mock requires `count`"]),
		("public static func mock(name: String, count: Int = 1, leaf: Leaf) -> Home {}", ["Home.mock requires `leaf`"]),
		("public static func mock(count: Int = 1, name: String) -> Home {}", ["Home.mock takes its parameters in another order"]),
		("public static func mock(name: String, count: Int = 1, leaf: Leaf? = nil) -> Home {}", []),
		("public static func other() -> Home {}", ["Home.mock is gone"]),
	])
	func losses_nameWhatACallerCanNoLongerWrite_whenMockChanges(current: String, losses: [String]) {
		let older = Self.offered("public static func mock(name: String, count: Int = 1) -> Home {}")
		#expect(Self.offered(current).losses(since: older) == losses)
	}

	@Test
	func losses_compareWithTheClosestDeclaration_whenAnEntryIsDeclaredTwice() {
		let older = Self.offered("public init(name: String) {}")
		#expect(Self.offered("init(count: Int) {}\n    public init(name: String) {}").losses(since: older) == [])
	}

	@Test(arguments: [
		("public init(name: String) {}\n    public init(count: Int) {}", []),
		("public init(name: String, count: Int = 1) {}", ["Home.init no longer takes `count`"]),
		("public init(name: String) {}\n    public static func mock() -> Home {}", ["Home.mock is gone"]),
	])
	func additions_nameWhatACallerOfTheOlderReleaseCouldNotWrite_unlessOnlyAFurtherDeclarationJoinsAnEntry(current: String, additions: [String]) {
		#expect(Self.offered(current).additions(since: Self.offered("public init(name: String) {}")) == additions)
	}

	private static func offered(_ member: String) -> GraphFuzzerOfferedParameters {
		GraphFuzzerOfferedParameters(generatedFiles: ["Home+SafeDI.swift": "extension Home {\n    \(member)\n}"])
	}
}
