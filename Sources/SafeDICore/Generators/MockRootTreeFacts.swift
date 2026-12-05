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
/// its world (`TypeFactsImports`, `TypeFactsSendableConfigurations`). A root its node records lay out
/// (`NodeRecordsObservation.laysOutMockRoots`), or one left with no tree, folds them once it is accepted, so no world's
/// table is kept until the roots are lowered; any other root folds them when its facts are made, which replaces the walks
/// of its tree. Where a test sets `TypeFactsImportsObservation.comparesWalk`, the walk's imports are computed too and the
/// two are compared, on every mock root of every test and fuzzer graph.
enum MockRootTreeFacts: Sendable {
	/// Folded over the root's world, which is not kept.
	case folded(Folded)
	/// The `Sendable` configuration types and the imports of a root with a tree, folded over its world when its facts are
	/// made, so its world is not kept.
	case readFromTree(sendableConfigurationTypeNames: Set<String>, fulfillers: Set<FulfillerImports.Fulfiller>)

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
				sendableConfigurationTypeNames: Folded.sendableConfigurationTypeNames(ofWorldRoot: worldRoot, of: instantiable),
				fulfillers: TypeFactsImports(root: worldRoot, buildingMock: true).fulfillers,
			)
		}
	}

	/// The concrete types whose configuration the mock reads in a `Sendable` scope, folded over its world: no root reads
	/// them from its tree.
	var sendableConfigurationTypeNames: Set<String> {
		switch self {
		case let .folded(folded):
			folded.sendableConfigurationTypeNames
		case let .readFromTree(sendableConfigurationTypeNames, _):
			sendableConfigurationTypeNames
		}
	}

	/// The modules the mock imports for the types its world builds, each with the type it is needed for: folded over the
	/// root's world (`TypeFactsImports`).
	var fulfillers: Set<FulfillerImports.Fulfiller> {
		switch self {
		case let .folded(folded):
			folded.fulfillers
		case let .readFromTree(_, fulfillers):
			fulfillers
		}
	}

	/// Hands `TypeFactsImportsObservation.comparesWalk`, where a test sets it, the imports the walk of `tree`, the mock root
	/// of `instantiable`, finds beside the fold's (`fulfillers`).
	func compareFulfillersWithWalk(of instantiable: Instantiable, tree: ScopeGenerator) async {
		guard let observer = TypeFactsImportsObservation.comparesWalk else { return }
		let walkedFulfillers = await GenerationWork.$observer.withValue(nil) {
			await tree.fulfillersOfTree(buildingMock: true)
		}
		observer(TypeFactsImportsComparison(root: "mock of " + instantiable.concreteInstantiable.asSource, foldedFulfillers: fulfillers, walkedFulfillers: walkedFulfillers))
	}
}
