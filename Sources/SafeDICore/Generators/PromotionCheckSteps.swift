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

/// The checks of a mock root, in the order promotion runs them, which is the order of its diagnostics: each root reports
/// the first it finds.
enum PromotionCheck: CaseIterable, Sendable {
	/// An `@Instantiated` dependency of a type with `@Forwarded` properties, anywhere in the mock's tree.
	case forwardedProperties
	/// One label declared twice by a type of the tree.
	case distinctLabels
	/// A rename the macro rejects.
	case renames
	/// A hand-written mock that takes a parameter the tree does not fulfill.
	case handWrittenMockParameters
	/// A cycle promotion makes.
	case cycles
	/// Children of the mock root that require one another.
	case childrenRequiringEachOther
	/// A forwarded property hidden in a promoted dependency's tree.
	case forwardedPropertyHiddenInPromotedTree
	/// A receive hidden in the mock's tree.
	case receiveHiddenInMockTree
	/// A receive hidden in a promoted dependency's tree.
	case hiddenReceivesInPromotedTrees
	/// A construction the emitting module cannot reach.
	case inaccessibleConstructions
}

/// The checks of a mock root as functions of its promotion plan, in `PromotionCheck`'s order. Each body is a stub until
/// the check reads records: the Scope path's checks run in `promoteMockRootScope` meanwhile.
struct PromotionCheckSteps: Sendable {
	/// Every check, in order, with its body.
	let steps: [(check: PromotionCheck, run: @Sendable (MockRootPromotionPlan) throws -> Void)]

	/// Every check, each with a body that finds nothing.
	static let stubbed = PromotionCheckSteps(steps: PromotionCheck.allCases.map { check in (check: check, run: { _ in }) })

	/// Runs each check on `plan`, in order, throwing the first error one finds.
	func run(on plan: MockRootPromotionPlan) throws {
		for step in steps {
			try step.run(plan)
		}
	}
}
