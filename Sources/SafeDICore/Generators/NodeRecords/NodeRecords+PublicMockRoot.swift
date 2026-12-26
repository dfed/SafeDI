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

/// What a public mock's root names that the records of its world read, where an internal mock's root names nothing of
/// the kind (`MockRootNames.publicMock`).
///
/// A public mock's body differs from an internal mock's where its nodes read it: a configured node is built by its type's
/// construction function (`Type.__safeDI_init(…, safeDIBuilder:)`, `MockLowering.PublicConstructionRecord`), handed the
/// builder of its module-level configuration (`__safeDI_<Module>_<Type>_MockConfiguration`), which is the type its
/// function takes its overrides as; and a child the root promotes reads first the value `mock()`'s caller passes for it
/// (`if let x { x } else …`). Every function is handed its overrides as an argument, as an internal mock's records hand
/// them, where the walk's tree captures each node's path from `safeDIOverrides`: numbered difference 48.
struct PublicMockRootNames: Sendable {
	/// The name of each configured type's module-level configuration, by concrete type
	/// (`PublicMockContext.configurationTypeNameByType`).
	let configurationTypeNameByType: [TypeDescription: String]
	/// The children the root promotes, which read the value `mock()` takes for them first (`publicMockPromotedProperties(of:among:)`).
	let promotedProperties: Set<Property>
	/// The parameter `mock()` takes for a promoted child where it is not the child's binding name
	/// (`PublicMockPlan.promotedParameterNames`).
	let promotedParameterNames: [Property: String]
	/// The values the tree receives by value whose wrapper `mock()` takes in their place, which the tree reads as the
	/// wrapper's instance (`MockLowering.RootSignature.instancesReadThroughWrapperParameters`).
	let instancesReadThroughWrapperParameters: Set<Property>

	/// The module-level configuration of `type`, a configured type, as a node's function takes it.
	func configurationType(of type: TypeDescription) -> TypeDescription? {
		configurationTypeNameByType[type].map { .simple(name: $0) }
	}
}

