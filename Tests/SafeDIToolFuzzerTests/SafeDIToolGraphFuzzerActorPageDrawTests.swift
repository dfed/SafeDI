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
import Testing
@testable import SafeDIToolTestSupport

/// The apps around a library page that holds an actor or is one (`GraphFuzzerActorPageDraw`), judged by Swift 6: ours must refuse
/// an app that Swift refuses as one module, and must build every app that release 2.4.6 builds.
struct SafeDIToolGraphFuzzerActorPageDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func cells_holdEachAppInBothOrders() {
		let cells = GraphFuzzerActorPageDraw.cells
		#expect(cells.count == 2_304)
		#expect(cells.count { $0.refusal == .inLibrary } == 384)
		#expect(cells.count { $0.refusal == .inApp } == 486)
		#expect(cells.count { $0.refusal == .inAppAsCapture } == 276)
		#expect(cells.count(where: \.isKnownSilentRace) == 54)
	}

	/// Each app that release 2.4.6 builds compiles.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the apps, which compile only when compile verification is enabled"), arguments: parts)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftBuilds_whereSafeDI246Does(part: Int) async throws {
		#expect(try await Self.refusedCells(in: GraphFuzzerActorPageDraw.modules(of: Self.cells(ofPart: part, where: { $0.refusal == nil }))) == [])
	}

	/// Each app that release 2.4.6’s code makes Swift refuse is refused, in the same module. Swift compiles no app whose library it
	/// refuses, and looks for what an app gives away only where it finds no captured value, so the kinds compile apart.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the apps, which compile only when compile verification is enabled"), arguments: GraphFuzzerActorPageDraw.Refusal.allCases, parts)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whereSafeDI246Does(refusal: GraphFuzzerActorPageDraw.Refusal, part: Int) async throws {
		let cells = Self.cells(ofPart: part, where: { $0.refusal == refusal })
		#expect(try await Self.refusedCells(in: GraphFuzzerActorPageDraw.modules(of: cells)) == cells.map(\.number))
	}

	/// Every app that Swift refuses as one module is refused with a library too, but for the race that release 2.4.6 leaves silent
	/// as well. The apps whose `@Sendable` functions capture the ledger compile apart, as above.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the apps, which compile only when compile verification is enabled"), arguments: [false, true], parts)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whereSwiftRefusesTheAppAsOneModule(isBuilderSendable: Bool, part: Int) async throws {
		let cells = Self.cells(ofPart: part, where: { ($0.hold == .sendableInstantiator) == isBuilderSendable })
		let refusedAsOneModule = try await Set(Self.refusedCells(in: GraphFuzzerActorPageDraw.oneModule(of: cells)))
		#expect(cells.filter { $0.refusal == nil && refusedAsOneModule.contains($0.number) }.map(\.number) == cells.filter(\.isKnownSilentRace).map(\.number))
	}

	// MARK: Private

	/// The cells compile in parts, since the time of a run of the tool grows with the types of its module.
	private static let parts = 0..<8

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func cells(ofPart part: Int, where isIncluded: (GraphFuzzerActorPageDraw.Cell) -> Bool) -> [GraphFuzzerActorPageDraw.Cell] {
		GraphFuzzerActorPageDraw.cells.filter(isIncluded).enumerated().filter { $0.offset % parts.count == part }.map(\.element)
	}

	/// The numbers of the cells that Swift refuses in the first of `modules` it refuses, sorted.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func refusedCells(in modules: [ModuleFixture]) async throws -> [Int] {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: modules,
			integration: .moduleInfo,
			compileVerification: .returningOutcomeOnly,
			checksEveryWorldReport: false,
			filesToDelete: &filesToDelete,
			generatesAsRunNoTestObserves: true,
		)
		let compilation = try #require(output.compilation)
		guard let failure = compilation.failure else { return [] }
		let numbers = try GraphFuzzerActorPageDraw.cellNumbers(refusedIn: failure)
		try #require(!numbers.isEmpty, "Swift refuses \(failure.moduleName) for no cell: \(failure.standardError)")
		return numbers.sorted()
	}
}
