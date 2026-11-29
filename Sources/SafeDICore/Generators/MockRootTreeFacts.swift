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

/// Where a mock root's imports and the `Sendable` configuration types its tree reads are read from, one reader for both
/// sources so they cannot diverge. A root its node records lay out (`NodeRecordsObservation.laysOutMockRoots`), or one
/// left with no tree, folds them over its world once it is accepted (`TypeFactsImports`, `TypeFactsSendableConfigurations`),
/// so no world's table is kept until the roots are lowered. Any other root reads them from its generator tree, as the
/// tree path did before node records, and builds no world for them: with the switch off a mock root's world graph is
/// never built for these facts. Where a test sets `TypeFactsImportsObservation.comparesWalk` or
/// `TypeFactsSendableConfigurationsObservation.comparesWalk`, the other source is computed too and the two are compared,
/// on every mock root of every test and fuzzer graph.
enum MockRootTreeFacts: Sendable {
	/// Folded over the root's world, which is not kept.
	case folded(Folded)
	/// Read from the root's generator tree. Its world root is kept only where a test compares the two sources, and is
	/// `nil` otherwise: each holds its world's frozen table until the roots are lowered.
	case readFromTree(worldRoot: ConstructionScope?)

	/// A mock root's imports and `Sendable` configuration types, folded over its world: what a root left with no tree
	/// reads, whatever the switch says.
	struct Folded: Sendable {
		/// The facts of the mock of `instantiable`, folded over its world, rooted at `worldRoot`; its `Sendable`
		/// configuration types only where `foldsSendableConfigurations`, which is false where the module folds every root's
		/// at once over the mock worlds' shared graph and reads none of one root's own.
		/// - Parameter join: The world's join with the mock worlds' columns (`MockWorldColumnsJoin`), where the module
		///   shares its mock worlds and the root is left unbuilt, from which the imports are joined, so that no root walks
		///   the subtrees the worlds share; where a test compares imports, the join is compared with the fold over the
		///   world built whole. `nil` folds them over the world (`TypeFactsImports`).
		init(worldRoot: ConstructionScope, of instantiable: Instantiable, join: MockWorldColumnsJoin?, foldsSendableConfigurations: Bool) {
			fulfillers = Self.fulfillers(worldRoot: worldRoot, of: instantiable, join: join)
			sendableConfigurationTypeNames = foldsSendableConfigurations ? TypeFactsSendableConfigurations(root: worldRoot, mockedTypeIsActor: instantiable.declarationType == .actorType).typeNames : []
		}

		/// The modules the mock imports for the types its world builds, each with the type it is needed for.
		let fulfillers: Set<FulfillerImports.Fulfiller>

		private static func fulfillers(worldRoot: ConstructionScope, of instantiable: Instantiable, join: MockWorldColumnsJoin?) -> Set<FulfillerImports.Fulfiller> {
			guard let join else {
				return TypeFactsImports(root: worldRoot, buildingMock: true).fulfillers
			}
			let joinedFulfillers = join.fulfillers
			if let observer = TypeFactsImportsObservation.comparesWalk {
				let builtWholeFulfillers = GenerationWork.$observer.withValue(nil) {
					TypeFactsImports(root: worldRoot, buildingMock: true).fulfillers
				}
				observer(TypeFactsImportsComparison(root: "mock of " + instantiable.concreteInstantiable.asSource, foldedFulfillers: joinedFulfillers, walkedFulfillers: builtWholeFulfillers))
			}
			return joinedFulfillers
		}

		/// The concrete types whose configuration the mock reads in a `Sendable` scope; empty where the module folds them
		/// over the mock worlds' shared graph.
		let sendableConfigurationTypeNames: Set<String>
	}

	/// The facts of a mock root with a tree whose world is rooted at `worldRoot`, folded over it where `foldsWorld`, its
	/// `Sendable` configuration types only where `foldsSendableConfigurations` (`Folded`).
	init(worldRoot: ConstructionScope, of instantiable: Instantiable, foldsWorld: Bool, foldsSendableConfigurations: Bool) {
		self = if foldsWorld {
			.folded(Folded(worldRoot: worldRoot, of: instantiable, join: nil, foldsSendableConfigurations: foldsSendableConfigurations))
		} else {
			.readFromTree(worldRoot: TypeFactsImportsObservation.comparesWalk != nil || TypeFactsSendableConfigurationsObservation.comparesWalk != nil ? worldRoot : nil)
		}
	}

	/// The concrete types whose configuration the mock of `instantiable` reads in a `Sendable` scope.
	func sendableConfigurationTypeNames(of instantiable: Instantiable, tree: ScopeGenerator) -> Set<String> {
		switch self {
		case let .folded(folded):
			if let observer = TypeFactsSendableConfigurationsObservation.comparesWalk {
				observer(TypeFactsSendableConfigurationsComparison(
					root: "mock of " + instantiable.concreteInstantiable.asSource,
					foldedTypeNames: folded.sendableConfigurationTypeNames,
					walkedTypeNames: tree.sendableConfigurationTypeNames(ofMockRootOf: instantiable),
				))
			}
			return folded.sendableConfigurationTypeNames
		case let .readFromTree(worldRoot):
			let walkedTypeNames = tree.sendableConfigurationTypeNames(ofMockRootOf: instantiable)
			if let observer = TypeFactsSendableConfigurationsObservation.comparesWalk, let worldRoot {
				observer(TypeFactsSendableConfigurationsComparison(
					root: "mock of " + instantiable.concreteInstantiable.asSource,
					foldedTypeNames: GenerationWork.$observer.withValue(nil) {
						TypeFactsSendableConfigurations(root: worldRoot, mockedTypeIsActor: instantiable.declarationType == .actorType).typeNames
					},
					walkedTypeNames: walkedTypeNames,
				))
			}
			return walkedTypeNames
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
		case let .readFromTree(worldRoot):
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
