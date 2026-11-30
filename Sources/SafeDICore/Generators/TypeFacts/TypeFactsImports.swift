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

/// What the file generated for a world's root needs imported for the types its tree builds: the union, over every
/// declaration the root reaches, of each declaration's own fact, which is the modules
/// `FulfillerImports.Fulfiller.fulfillers(building:forPropertyOfType:callingHandWrittenMock:)` names for building its
/// type as its property. Read from the declarations alone, never from a generator tree: a node stands for every place
/// of its declaration, so the union over the nodes is the union over the places, however many paths reach them.
///
/// The root reaches every node, so its union is the union of every node's own fact, and no node's set is built. A
/// reader of a subtree's union (the capture check, tier omissions) folds it bottom-up over the components, which are
/// numbered so that every component a node reaches comes before it (`OrderedGraph.componentByNode`).
///
/// A mock world's declaration builds its type with its hand-written mock where the mock's return type fits the property
/// (`buildingMock`), so its fact also names the module that writes that mock, as the mock's tree builds it. A mock
/// root's file adds what lies outside its world's declarations: the mocked type's own module and its `mock()`'s
/// defaults (`ScopeGenerator.fulfillersOfMockOutsideTree(mockDefaults:)`). It holds the fulfillers only, for as long
/// as its owner keeps it.
struct TypeFactsImports: Sendable {
	init(root: ConstructionScope, buildingMock: Bool) {
		// The declarations the root builds: the properties each instantiates, then the fills it passes. An alias or a hole
		// builds no type, so it imports nothing.
		let graph = OrderedGraph(root: TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)) { declaration in
			var targets = [TypeFactsDeclaration]()
			for case let .instantiated(property, child, erasedToConcreteExistential, propertyID) in declaration.scope.propertiesToGenerate {
				targets.append(TypeFactsDeclaration(scope: child, property: property, propertyID: propertyID, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false))
			}
			for case let .fill(hole, child, fillContext) in declaration.scope.holeArguments {
				targets.append(TypeFactsDeclaration(scope: child, property: hole.property, propertyID: fillContext.propertyID, erasedToConcreteExistential: hole.erasedToConcreteExistential, isFill: true))
			}
			return targets
		}
		self.init(declarations: graph.nodes, buildingMock: buildingMock)
	}

	/// The imports of the root a world's walk is of, read from the declarations it already ordered: its leaves, an alias
	/// or a hole, build no type, and every other declaration is one the walk above orders too.
	init(walk: TypeFactsWalk) {
		self.init(declarations: walk.graph.nodes.filter { $0.key.leaf == .none }, buildingMock: false)
	}

	private init(declarations: [TypeFactsDeclaration], buildingMock: Bool) {
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		for declaration in declarations {
			fulfillers.formUnion(Self.fulfillers(of: declaration, buildingMock: buildingMock))
		}
		self.fulfillers = fulfillers
		GenerationWork.record(declarations.count, by: .collectingTypesOfATree)
	}

	/// The fact of one declaration that builds its type, which the root's union is of: the modules
	/// `FulfillerImports.Fulfiller.fulfillers(building:forPropertyOfType:callingHandWrittenMock:)` names for building its type
	/// as its property, calling its hand-written mock where `buildingMock` and the mock's return type fits the property.
	/// The root is built as no property, so it has no fact of its own: it alone has none.
	static func fulfillers(of declaration: TypeFactsDeclaration, buildingMock: Bool) -> Set<FulfillerImports.Fulfiller> {
		guard let property = declaration.property else { return [] }
		let instantiatedType = property.typeDescription.asInstantiatedType
		return FulfillerImports.Fulfiller.fulfillers(
			building: declaration.scope.instantiable,
			forPropertyOfType: instantiatedType,
			callingHandWrittenMock: buildingMock && declaration.scope.instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiatedType),
		)
	}

	/// The modules the root's file needs imported for the types its tree builds, each with the type it is needed for.
	let fulfillers: Set<FulfillerImports.Fulfiller>
}

/// The imports of each root the fold finds beside those the walk of its generator tree finds
/// (`ScopeGenerator.fulfillersOfTree(buildingMock:)`), handed to `comparesWalk`, which the tests set, never the tool: the
/// two must be equal on every test and fuzzer graph. Whichever of the two the generated file does not read (a mock root's
/// reads the walk unless its node records lay it out, `MockRootTreeFacts`) runs only where it is set, uncounted by
/// `GenerationWork`.
public enum TypeFactsImportsObservation {
	@TaskLocal public static var comparesWalk: TaskLocalFunction<@Sendable (TypeFactsImportsComparison) -> Void>?
}

/// One root's imports, from the fold and from the walk.
public struct TypeFactsImportsComparison: Sendable {
	/// The root's type.
	public let root: String
	/// What the generated file imports: the fold's.
	public let foldedFulfillers: Set<FulfillerImports.Fulfiller>
	/// What the walk of the root's generator tree finds.
	public let walkedFulfillers: Set<FulfillerImports.Fulfiller>
}
