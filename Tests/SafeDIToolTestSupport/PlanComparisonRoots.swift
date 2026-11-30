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

import SafeDICore

/// Has the comparisons of a production root's per-type plan with today's tree run only for the roots whose shape the plan
/// admits (`RootTreeChoiceObservation.comparesOnlyRootsThePlanAdmits`), except in a test that observes a comparison.
enum PlanComparisonRoots {
	/// Runs `operation` comparing only the roots whose shape the plan admits, unless a test observes a comparison.
	static func comparingOnlyThoseThePlanAdmits<Result>(_ operation: () async throws -> Result) async throws -> Result {
		let observesNoComparison = VariantBodyObservation.observer == nil
			&& PlanBodiesObservation.observer == nil
			&& PlanCallsObservation.observer == nil
			&& TwinIdentityObservation.observer == nil
			&& PlanCodeObservation.observer == nil
			&& PlanSendableObservation.observer == nil
			&& MockVariantBodyObservation.observer == nil
			&& MockVariantBodyObservation.planObserver == nil
		return try await RootTreeChoiceObservation.$comparesOnlyRootsThePlanAdmits.withValue(observesNoComparison || RootTreeChoiceObservation.comparesOnlyRootsThePlanAdmits) {
			try await operation()
		}
	}
}
