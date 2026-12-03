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

/// Lets a test compare a mock root's tree with the bodies its plan builds. Test only.
public enum MockVariantBodyObservation {
	/// Called, for each place of a mock root's tree that reaches a cycle, with the mocked type, what the place is, and
	/// the receives today's place and its body pass `nil`, each sorted.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (_ mockRoot: String, _ place: String, _ todaysUnavailableProperties: [String], _ bodysUnavailableProperties: [String]) -> Void>?
	/// Called, for each mock root that reaches a cycle, with the mocked type, each body of a type on a cycle the plan
	/// builds, in the order the plan first calls it, and the bodies today's places of such types take that the plan does
	/// not build.
	@TaskLocal public static var planObserver: TaskLocalFunction<@Sendable (_ mockRoot: String, _ bodiesOfPlan: [String], _ todaysBodiesPlanLacks: [String]) -> Void>?
}

extension DependencyTreeGenerator {

	/// Whether `scope`'s tree instantiates a call of another module's public mock.
	private static func reachesCallOfPublicMock(from scope: Scope) -> Bool {
		var visited = Set<ObjectIdentifier>()
		var scopesToVisit = [scope]
		while let scope = scopesToVisit.popLast() {
			guard visited.insert(ObjectIdentifier(scope)).inserted else { continue }
			guard scope.publicMockCall == nil else { return true }
			for case let .instantiated(_, childScope, _) in scope.propertiesToGenerate {
				scopesToVisit.append(childScope)
			}
		}
		return false
	}

	/// The labels a body of `scope` built as `property` is keyed by: those its tree reads from above, and its own.
	private static func labels(readBy scope: Scope, builtAs property: Property) -> [String] {
		var labelSet = Set(VariantBodies.sortedLabelsReadFromAbove(inTreeOf: scope))
		labelSet.insert(property.label)
		return labelSet.sorted()
	}
}
