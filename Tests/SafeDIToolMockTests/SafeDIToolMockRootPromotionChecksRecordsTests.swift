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

import Foundation
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Promotion's records path checks a mock root's declarations, promoted trees and constructions from its promotion plan
/// (`DependencyTreeGenerator.validateDeclarations(inMockTreeOf:rows:compilesGeneratedMocks:)`,
/// `receivesPassedNil(inMockTreeOf:rows:)` and `validateConstructions(inMockTreeOf:rows:emittingModule:extendedTypes:compilesGeneratedMocks:)`),
/// beside the Scope path's checks, which generation reads. The executors' oracle (`MockRootPromotionRecordsChecks`) holds
/// every test to the two finding alike; these cells run shapes only the records path's walks treat apart.
struct SafeDIToolMockRootPromotionChecksRecordsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func receivesPassedNil_findsForwardedPropertyTheScopePathFinds_whenHiddenReceiverInstantiatesDependencyBeforeIt() async throws {
		// `Row` declares an `@Instantiated` dependency before its receive of the forwarded label, which the walk beneath
		// `Feed`'s hiding receive passes over before it finds the receive `Feed` hides.
		let comparisons = try await checkComparisons(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(session: Session, feed: Feed) { self.session = session; self.feed = feed }
			    @Forwarded let session: Session
			    @Received let feed: Feed
			}
			""",
			"""
			@Instantiable
			public final class Feed: Instantiable {
			    public init(session: Instantiator<Session>, row: Row) { self.session = session; self.row = row }
			    @Received let session: Instantiator<Session>
			    @Instantiated let row: Row
			}
			""",
			"""
			@Instantiable
			public final class Row: Instantiable {
			    public init(badge: Badge, session: Session) { self.badge = badge; self.session = session }
			    @Instantiated let badge: Badge
			    @Received let session: Session
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(comparisons.map(\.checks) == ["declarations", "children requiring each other", "children’s trees", "promoted trees"])
		#expect(comparisons.allSatisfy { $0.records == $0.scopes })
		#expect(comparisons.last?.records.contains("`session: Session` is hidden in chain: Feed -> Row") == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func validateChildrenDoNotRequireEachOther_reportsRenameTheScopePathReports_whenPromotedTreeHoldsRenameContradictingOwnProperty() async throws {
		// No root builds `Holder`, so only `Screen`'s mock, which promotes it, walks its tree, where `Child`'s rename names
		// another type than `Child`'s own `x: X`.
		let comparisons = try await checkComparisons(of: [
			"""
			public protocol Vendor {}

			@Instantiable
			public final class X: Vendor, Instantiable { public init() {} }
			""",
			"""
			@Instantiable
			public final class X2: Vendor, Instantiable { public init() {} }
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(x: X, vendor: Vendor) { self.x = x; self.vendor = vendor }
			    @Instantiated let x: X
			    @Received(fulfilledByDependencyNamed: "x", ofType: X2.self) let vendor: Vendor
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(child: Child) { self.child = child }
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(holder: Holder) { self.holder = holder }
			    @Received let holder: Holder
			}
			""",
		])
		let childrensTrees = try #require(comparisons.first { $0.checks == "children’s trees" })
		#expect(childrensTrees.records == childrensTrees.scopes)
		#expect(childrensTrees.records.contains("renames `x: X2`, but `Child` declares `x: X`"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func validateChildrenDoNotRequireEachOther_reportsCycleTheScopePathReports_whenPromotedTreeHoldsSiblingsRequiringEachOther() async throws {
		// No root builds `Holder`, so only `Screen`'s mock, which promotes it, walks its tree, where `Holder`'s children `p`
		// and `q` each receive the other.
		let comparisons = try await checkComparisons(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(holder: Holder) { self.holder = holder }
			    @Received let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(p: Instantiator<P>, q: Q) { self.p = p; self.q = q }
			    @Instantiated let p: Instantiator<P>
			    @Instantiated let q: Q
			}
			""",
			"""
			@Instantiable
			public final class P: Instantiable {
			    public init(q: Q) { self.q = q }
			    @Received let q: Q
			}
			""",
			"""
			@Instantiable
			public final class Q: Instantiable {
			    public init(p: Instantiator<P>) { self.p = p }
			    @Received let p: Instantiator<P>
			}
			""",
		])
		let childrensTrees = try #require(comparisons.first { $0.checks == "children’s trees" })
		#expect(childrensTrees.records == childrensTrees.scopes)
		#expect(childrensTrees.records.contains("Dependency cycle: @Instantiated `p: Instantiator<P>` -> @Received `q: Q` -> @Received `p: Instantiator<P>`"))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The checks both paths ran on each mock root of a run over `swiftFileContent`, in the order the Scope path ran them,
	/// whether or not the run throws.
	@inline(never)
	@_optimize(none)
	private mutating func checkComparisons(of swiftFileContent: [String]) async throws -> [MockRootPromotionCheckComparison] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootPromotionCheckComparison.self)
		_ = try? await MockRootPromotionObservation.$comparesChecks.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: swiftFileContent,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var collected = [MockRootPromotionCheckComparison]()
		for await comparison in comparisons {
			collected.append(comparison)
		}
		return collected
	}
}
