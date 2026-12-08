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

/// Where a mock root's imports and the `Sendable` configuration types it reads are read from: every root folds both over
/// its world (`TypeFactsImports`, `TypeFactsSendableConfigurations`), once it is accepted, so no world's table is kept
/// until the roots are lowered.
enum MockRootTreeFacts {
	/// A mock root's imports and `Sendable` configuration types, folded over its world: what a root left with no tree
	/// reads.
	struct Folded: Sendable {
		/// The facts of the mock of `instantiable`, folded over its world, rooted at `worldRoot`.
		init(worldRoot: ConstructionScope, of instantiable: Instantiable) {
			fulfillers = TypeFactsImports(root: worldRoot, buildingMock: true).fulfillers
			sendableConfigurationTypeNames = Self.sendableConfigurationTypeNames(ofWorldRoot: worldRoot, of: instantiable)
		}

		/// The concrete types whose configuration the mock of `instantiable` reads in a `Sendable` scope, folded over its world,
		/// rooted at `worldRoot`: what a root left with no tree reads where the module shares its mock worlds, whose imports a
		/// clean root reads from the shared graph instead (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:rowsVisited:)`).
		static func sendableConfigurationTypeNames(ofWorldRoot worldRoot: ConstructionScope, of instantiable: Instantiable) -> Set<String> {
			TypeFactsSendableConfigurations(root: worldRoot, mockedTypeIsActor: instantiable.declarationType == .actorType).typeNames
		}

		/// The modules the mock imports for the types its world builds, each with the type it is needed for.
		let fulfillers: Set<FulfillerImports.Fulfiller>
		/// The concrete types whose configuration the mock reads in a `Sendable` scope.
		let sendableConfigurationTypeNames: Set<String>
	}
}
