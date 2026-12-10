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

/// Sharing between a module's seams' own-root worlds (`SeamWorldSharingObservation`): where two seams' own roots reach a
/// declaration in common, the module lays their roots out from one shared graph's rows. Each test reads the report the
/// layouts hand the observer, and every test requires that sharing changes no seam's code: each seam's layout from the
/// shared graph equals its layout from its world built whole (`SeamWorldSharingReport.differences`).
struct SafeDIToolSeamWorldSharingTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutEverySeamFromSharedRowsAsFromItsWholeWorld_whenTwentyFourSeamsInPermutedOrderShareOneSubtreeAtMixedTiers() async throws {
		// Twenty-four seams, declared in a permuted order, each build `shared`, whose tree receives `token` and builds a
		// `Leaf` behind an instantiator; every odd seam also builds a `Holder`, which receives an internal `Secret` only if
		// available, a pass-through that gives the seam a narrower tier. The rows of `shared`'s tree are made once, and each
		// seam's code is that of its world built whole.
		let seamNames = (0..<24).map { "Seam\(($0 * 7) % 24)" }
		let seams = seamNames.map { name in
			let number = Int(name.dropFirst("Seam".count))!
			return seamFixtureType(named: name, isSeam: true, declarations: ["@Instantiated let shared: Shared"] + (number % 2 == 1 ? ["@Instantiated let holder: Holder"] : []))
		}
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete, files: seams + Self.sharedSubtree + [Self.holder, Self.secret])
		#expect(report.worlds.map(\.seam) == seamNames.sorted())
		#expect(report.worlds.allSatisfy { $0.rowsTaken > 0 })
		#expect(report.differences == [])
		#expect(report.declarationsMissingBeforeSettle == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysEachSeamOutAsItSettles_whenSeamsReachNoDeclarationInCommon() async throws {
		// Each seam builds a tree of its own, so no component may share a row: each lays its seams out in the pass that
		// settles it, as a module without sharing does, and no layout waits for a shared graph.
		let reports = try await Self.sharingReports(filesToDelete: &filesToDelete, files: [
			seamFixtureType(named: "First", isSeam: true, declarations: ["@Instantiated let left: Left"]),
			seamFixtureType(named: "Second", isSeam: true, declarations: ["@Instantiated let right: Right"]),
			seamFixtureType(named: "Left", declarations: ["@Received let token: Token"]),
			seamFixtureType(named: "Right", declarations: ["@Received let token: Token"]),
			Self.token,
		])
		#expect(reports.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSharedSubtreeAsFromWholeWorlds_whenOneSeamTakesLabelAsParameterAndAnotherBuildsIt() async throws {
		// `Taking` passes `token` through from its caller; `Building` builds its own. Both build `shared`, whose tree reads
		// `token` by value either way.
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete, files: [
			seamFixtureType(named: "Taking", isSeam: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Building", isSeam: true, declarations: ["@Instantiated let token: Token", "@Instantiated let shared: Shared"]),
		] + Self.sharedSubtree)
		#expect(report.worlds.map(\.seam) == ["Building", "Taking"])
		#expect(report.differences == [])
		#expect(report.declarationsMissingBeforeSettle == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSharedSubtreeAsFromWholeWorlds_whenSomeSeamsDeclareBuilderLabelTheSubtreeDeclaresToo() async throws {
		// `shared`'s tree builds `leafBuilder` and closes a cycle back on `shared` through `Leaf`'s `sharedBuilder`; half the
		// seams also build a `leafBuilder` of another type at their root, so the names of the builder functions around the
		// cycle differ between seams that take the same rows.
		let seamNames = (0..<8).map { "Namer\($0)" }
		let seams = seamNames.enumerated().map { index, name in
			seamFixtureType(named: name, isSeam: true, declarations: ["@Instantiated let sharedBuilder: Instantiator<Shared>"] + (index % 2 == 0 ? ["@Instantiated let leafBuilder: Instantiator<Other>"] : []))
		}
		let cyclicLeaf = seamFixtureType(named: "Leaf", declarations: ["@Received let token: Token", "@Instantiated let sharedBuilder: Instantiator<Shared>"])
		let report = try await Self.sharingReport(filesToDelete: &filesToDelete, files: seams + [
			Self.sharedSubtree[0],
			cyclicLeaf,
			seamFixtureType(named: "Other", declarations: []),
			Self.token,
		])
		#expect(report.worlds.map(\.seam) == seamNames)
		#expect(report.differences == [])
		#expect(report.declarationsMissingBeforeSettle == 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compilesEverySeamOfModule_whenFillOfSendablePlaceBuildsTypeAnotherSeamBuilds() async throws {
		// `Outer0` calls `Inner`, whose place `router` is built inside `profileBuilder`'s `@Sendable` builder function, so
		// `App` fills it in a `@Sendable` function, whose tree builds `Shared`; `Outer1` builds `Shared` too, and `Outer0`'s
		// `Box` builds it again, so the two seams' own roots may share rows. Each module's
		// generated code compiles, and every seam laid out from shared rows is laid out as from its world built whole.
		let feature = [
			"public protocol Router: Sendable {}",
			seamFixtureType(named: "Profile", declarations: ["@Instantiated let router: any Router"], conformances: ", Sendable"),
			seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let profileBuilder: SendableInstantiator<Profile>"], conformances: ", Sendable"),
		]
		let app = [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultRouter", fulfilling: "Router", declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Shared", declarations: ["@Instantiated let leaf: Leaf"], conformances: ", Sendable"),
			seamFixtureType(named: "Leaf", declarations: [], conformances: ", Sendable"),
			seamFixtureType(named: "Box", declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Outer0", isSeam: true, declarations: ["@Instantiated let inner: Inner", "@Instantiated let box: Box"]),
			seamFixtureType(named: "Outer1", isSeam: true, declarations: ["@Instantiated let shared: Shared"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let outer0: Outer0", "@Instantiated let outer1: Outer1"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: SeamWorldSharingReport.self)
		_ = try await SeamWorldSharingObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		for await report in stream {
			#expect(report.differences == [])
			#expect(report.declarationsMissingBeforeSettle == 0)
		}
	}

	// MARK: Fixtures

	/// `Shared`, which receives `token` and builds `Leaf` behind an instantiator, and `Leaf`, which receives `token` too.
	private static let sharedSubtree = [
		seamFixtureType(named: "Shared", declarations: ["@Received let token: Token", "@Instantiated let leafBuilder: Instantiator<Leaf>"]),
		seamFixtureType(named: "Leaf", declarations: ["@Received let token: Token"]),
		token,
	]

	private static let token = seamFixtureType(named: "Token", declarations: [])

	/// A type that receives an internal `Secret` only if available, which narrows the tier of a seam that builds it.
	private static let holder = """
	@Instantiable
	public struct Holder: Instantiable {
	    init(secret: Secret?) {
	        self.secret = secret
	    }

	    @Received(onlyIfAvailable: true) let secret: Secret?
	}
	"""

	/// An internal type, which narrows the tier of a seam that receives it.
	private static let secret = """
	@Instantiable
	struct Secret: Instantiable {
	    init() {}
	}
	"""

	// MARK: Private

	private var filesToDelete: [URL]

	/// The one sharing report a run of `files`, one module, hands the observer.
	private static func sharingReport(filesToDelete: inout [URL], files: [String]) async throws -> SeamWorldSharingReport {
		let reports = try await sharingReports(filesToDelete: &filesToDelete, files: files)
		#expect(reports.count == 1, "The module’s own-root layouts handed the sharing observer \(reports.count) reports")
		return try #require(reports.first)
	}

	/// The sharing reports a run of `files`, one module, hands the observer: one where some seams lay their own roots out
	/// after every component settles, and none where each lays them out as it settles.
	private static func sharingReports(filesToDelete: inout [URL], files: [String]) async throws -> [SeamWorldSharingReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: SeamWorldSharingReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await SeamWorldSharingObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		var reports = [SeamWorldSharingReport]()
		for await report in stream {
			reports.append(report)
		}
		return reports
	}
}
