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

import SwiftParser
import SwiftSyntax
import Testing
@testable import SafeDICore

/// The module-wide pass that decides which builders spell their type's `mockAttributes` walks what the mock roots reach
/// once per distinct spelling, so its steps grow no faster than the module.
struct MockBuilderIsolationStepCountTests {
	@Test
	func builderAttributes_takesAtMostTwiceTheSteps_whenMockRootsDouble() {
		let steps = [20, 40].map { rootCount in
			MockBuilderIsolation.builderAttributes(among: Self.instantiables(rootCount: rootCount), additionalMocksToGenerate: []).stepCount
		}
		#expect(steps[0] > 0)
		#expect(steps[1] <= 2 * steps[0], "\(steps[0]) steps for 20 mock roots, \(steps[1]) for 40")
	}

	/// `rootCount` main-actor mock roots, every other one spelling no `mockAttributes`, each building a screen of its own
	/// and the shared `Loader`, whose initializer spells nothing, so the pass walks to learn the loader's callers.
	private static func instantiables(rootCount: Int) -> [TypeDescription: Instantiable] {
		var source = """
		@Instantiable(mockAttributes: "@MainActor")
		public final class Loader: Instantiable {
			public init() {}
		}

		"""
		for index in 0..<rootCount {
			let mockAttributes = index.isMultiple(of: 2) ? "mockAttributes: \"@MainActor\", " : ""
			source += """
			@Instantiable(mockAttributes: "@MainActor")
			public final class Screen\(index): Instantiable {
				public init(loader: Loader) {
					self.loader = loader
				}

				@Instantiated let loader: Loader
			}

			@Instantiable(\(mockAttributes)generateMock: true)
			public final class Root\(index): Instantiable {
				public init(screen\(index): Screen\(index), loader: Loader) {
					self.screen\(index) = screen\(index)
					self.loader = loader
				}

				@Instantiated let screen\(index): Screen\(index)
				@Instantiated let loader: Loader
			}

			"""
		}
		let fileVisitor = FileVisitor()
		fileVisitor.walk(Parser.parse(source: source))
		var instantiables = [TypeDescription: Instantiable]()
		for instantiable in fileVisitor.instantiables {
			instantiables[instantiable.concreteInstantiable] = instantiable
		}
		return instantiables
	}
}
