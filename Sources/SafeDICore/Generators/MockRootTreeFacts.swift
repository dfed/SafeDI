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

/// Where a mock root's imports and the `Sendable` configuration types it reads are read from. Every root folds its
/// `Sendable` configuration types over its world (`TypeFactsSendableConfigurations`). A root its node records lay out
/// (`NodeRecordsObservation.laysOutMockRoots`), or one left with no tree, folds its imports over its world too once it is
/// accepted (`TypeFactsImports`), so no world's table is kept until the roots are lowered. Any other root reads its
/// imports from its generator tree, as the tree path did before node records. Where a test sets
/// `TypeFactsImportsObservation.comparesWalk`, the other source of the imports is computed too and the two are compared,
/// on every mock root of every test and fuzzer graph.
enum MockRootTreeFacts: Sendable {
	/// Folded over the root's world, which is not kept.
	case folded(Folded)
	/// Imports read from the root's generator tree, beside the `Sendable` configuration types folded over its world. Its
	/// world root is kept only where a test compares the two sources of its imports, and is `nil` otherwise: each holds its
	/// world's frozen table until the roots are lowered.
	case readFromTree(worldRoot: ConstructionScope?, sendableConfigurationTypeNames: Set<String>)

	/// A mock root's imports and `Sendable` configuration types, folded over its world: what a root left with no tree
	/// reads, whatever the switch says.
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

	/// The facts of a mock root with a tree whose world is rooted at `worldRoot`, folded over it where `foldsWorld`.
	init(worldRoot: ConstructionScope, of instantiable: Instantiable, foldsWorld: Bool) {
		self = if foldsWorld {
			.folded(Folded(worldRoot: worldRoot, of: instantiable))
		} else {
			.readFromTree(
				worldRoot: TypeFactsImportsObservation.comparesWalk != nil ? worldRoot : nil,
				sendableConfigurationTypeNames: Folded.sendableConfigurationTypeNames(ofWorldRoot: worldRoot, of: instantiable),
			)
		}
	}

	/// The concrete types whose configuration the mock reads in a `Sendable` scope, folded over its world whatever its
	/// imports are read from: no root reads them from its tree.
	var sendableConfigurationTypeNames: Set<String> {
		switch self {
		case let .folded(folded):
			folded.sendableConfigurationTypeNames
		case let .readFromTree(_, sendableConfigurationTypeNames):
			sendableConfigurationTypeNames
		}
	}

	/// The modules the mock of `instantiable` imports for the types its tree builds, each with the type it is needed for.
	func fulfillersOfTree(of instantiable: Instantiable, tree: ScopeGenerator) async -> Set<FulfillerImports.Fulfiller> {
		switch self {
		case let .folded(folded):
			let foldedFulfillers = folded.fulfillers
			if let observer = TypeFactsImportsObservation.comparesWalk {
				let walkedFulfillers = await GenerationWork.$observer.withValue(nil) {
					await tree.fulfillersOfTree(buildingMock: true)
				}
				observer(TypeFactsImportsComparison(root: "mock of " + instantiable.concreteInstantiable.asSource, foldedFulfillers: foldedFulfillers, walkedFulfillers: walkedFulfillers))
			}
			return foldedFulfillers
		case let .readFromTree(worldRoot, _):
			let walkedFulfillers = await tree.fulfillersOfTree(buildingMock: true)
			if let observer = TypeFactsImportsObservation.comparesWalk, let worldRoot {
				let foldedFulfillers = GenerationWork.$observer.withValue(nil) {
					TypeFactsImports(root: worldRoot, buildingMock: true).fulfillers
				}
				observer(TypeFactsImportsComparison(root: "mock of " + instantiable.concreteInstantiable.asSource, foldedFulfillers: foldedFulfillers, walkedFulfillers: walkedFulfillers))
			}
			return walkedFulfillers
		}
	}
}
