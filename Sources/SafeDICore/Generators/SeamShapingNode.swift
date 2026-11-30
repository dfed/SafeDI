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

/// What shaping a seam's builders reads of one scope of the seam's tree (`DependencyTreeGenerator.shapedBuilders`,
/// `scopeEnumsByType`, `LevelsOfEveryHoleType`, `SeamDeclarationGraph`): the tree's generators answer it today, and a view of
/// the seam's facts, built along the routes to its places and calls, is to answer it alike, so the signature is written
/// without the tree. Each requirement is the generator's member of the same name.
protocol SeamShapingNode: AnyObject, Sendable {
	/// The scope's children, in the order the tree holds them.
	var children: [Self] { get }
	/// The scope's children in the order the generated code builds them, each with the properties its own children are
	/// generated before (`ScopeGenerator.orderedChildrenComputedAfresh(propertiesGeneratedLater:)`).
	func shapingChildren(propertiesGeneratedLater: Set<Property>) -> [SeamShapingChild<Self>]
	var holeSite: (property: Property, erasedToConcreteExistential: Bool)? { get }
	var fillHole: SeamSignature.Hole? { get }
	var fillKey: String? { get }
	var fillEmitsCode: Bool { get }
	var builtInstantiable: Instantiable? { get }
	var property: Property? { get }
	var buildsInSendableFunction: Bool { get }
	func buildsInSendableFunction(ofFill fill: Self) -> Bool
	var passedUpHoles: [SeamSignature.Hole] { get }
	var calledBuilders: CalledBuilders? { get }
	var containsBuildSite: Bool { get }
	var passesUpBuilder: Bool { get }
	var holdsCallReenteringEnclosingFill: Bool { get }
	var closesPropertyCycle: Bool { get }
	/// The parameters of the builder function a lazy cycle closes on that this scope declares or, for a cycle-closing
	/// scope, passes (`ScopeGenerator.cycleParameters`), as a level nested by type carries them.
	var levelCycleParameters: [DependencyTreeGenerator.LevelCycleParameter] { get }
	var reboundProperties: [Property] { get }
	var declaresCycleParameters: Bool { get }
	func areMembersOfOneLoop(childAt childIndex: Int, _ otherIndex: Int) -> Bool
	var onlyIfAvailableUnwrappedReceivedProperties: Set<Property> { get }
	var enclosingFillsPassed: [(key: String, calledHole: SeamSignature.Hole)] { get }
}

/// A child of a scope in the order the generated code builds it (`ScopeGenerator.OrderedChild`).
struct SeamShapingChild<Node: SeamShapingNode> {
	let node: Node
	/// The properties the child's own children are generated before.
	let propertiesGeneratedLater: Set<Property>
}

extension ScopeGenerator: SeamShapingNode {
	nonisolated var levelCycleParameters: [DependencyTreeGenerator.LevelCycleParameter] {
		cycleParameters.map { DependencyTreeGenerator.LevelCycleParameter(property: $0.property, receivingType: $0.receiver.chain.last, declarationLocation: $0.receiver.declarationLocation) }
	}

	nonisolated func shapingChildren(propertiesGeneratedLater: Set<Property>) -> [SeamShapingChild<ScopeGenerator>] {
		orderedChildrenComputedAfresh(propertiesGeneratedLater: propertiesGeneratedLater).map { SeamShapingChild(node: $0.generator, propertiesGeneratedLater: $0.propertiesGeneratedLater) }
	}
}
