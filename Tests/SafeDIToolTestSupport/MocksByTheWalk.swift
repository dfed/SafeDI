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
import Testing

/// Runs `body` with every mock written by the tree's walk: the switches of mocks laid out from node records off
/// (`NodeRecordsObservation.laysOutMockRoots`, `recordsFilledCalls`, `recordsMockFilledCalls` and `sharesMockWorlds`, and
/// `MockBuilderHomesObservation.writesHomes`), as before mocks were laid out by default. A test that compares a mock laid
/// out from node records with the walk's builds the walk's side so; it goes with the tree in 2.4.7. A sweep's
/// switches turn none of them on, and neither does a test inside `body`.
func generatingMocksByTheWalk<Result>(_ body: () async throws -> Result) async rethrows -> Result {
	try await NodeRecordsObservation.$laysOutMockRoots.withValue(false) {
		try await NodeRecordsObservation.$recordsFilledCalls.withValue(false) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(false) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(false) {
					// A sweep's switches (`NodeRecordsChecks`) turn none of them on here.
					try await NodeRecordsChecks.$pinnedLaysOutMockRoots.withValue(false) {
						try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(false) {
							try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(false) {
								try await NodeRecordsObservation.$recordsMockFilledCalls.withValue(false) {
									try await body()
								}
							}
						}
					}
				}
			}
		}
	}
}

/// Generates every mock by the walk while the test runs (`generatingMocksByTheWalk(_:)`). Only the tests of what the walk
/// observes carry it (names, root-level bindings, captures and the tree's checks of a mock root, which the walk still
/// works out for the roots node records refuse), and they go with the tree in 2.4.7.
struct MocksByTheWalkTrait: TestTrait, TestScoping {
	func provideScope(for _: Test, testCase _: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
		try await MockLayout.byTheWalk.generating {
			try await function()
		}
	}
}

/// How a test of what the walk observes generates its mocks: by the walk, or laid out from node records, as `generate`
/// ships them. A test of the walk's observations takes it as an argument, so that it also states what a laid-out root
/// observes, until the tree is deleted.
enum MockLayout: CaseIterable, Sendable {
	case byTheWalk
	case laidOut

	/// Runs `body` with mocks generated this way. By the walk, it binds the switches' defaults alone, not
	/// `generatingMocksByTheWalk(_:)`'s pins, so that a switch the test turns on still turns on.
	func generating<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		switch self {
		case .byTheWalk:
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(false) {
				try await NodeRecordsObservation.$recordsFilledCalls.withValue(false) {
					try await NodeRecordsObservation.$sharesMockWorlds.withValue(false) {
						try await MockBuilderHomesObservation.$writesHomes.withValue(false) {
							try await NodeRecordsObservation.$recordsMockFilledCalls.withValue(false) {
								try await body()
							}
						}
					}
				}
			}
		case .laidOut:
			try await body()
		}
	}
}

extension Trait where Self == MocksByTheWalkTrait {
	/// The trait of the tests of what the walk observes, which generate every mock by the walk (`MocksByTheWalkTrait`).
	static var mocksByTheWalk: Self {
		Self()
	}
}
