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

/// Finding the routes that name the cases of a library type’s places (`SeamPlacesDrafts.namingRoutes`) takes work in
/// proportion to the types of the library’s tree: `Hub`, a library type, builds a chain of types whose last
/// holds `api: any Api`, or a lattice of types each built both to its right and beneath, each holding one or the far corner
/// alone, which the most routes meet on.
struct SafeDIToolSeamPlaceNamingGrowthTests: ~Copyable {
	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_namesPlaceInProportionToTheChain_whenLibrarysTreeIsChainWhoseLastTypeHoldsPlace() async throws {
		var work = [Int]()
		for length in [8, 16, 32] {
			var feature = ["public protocol Api {}"]
			for index in 0..<length {
				let next = index + 1 < length ? "@Instantiated public let next: C\(index + 1)" : "@Instantiated public let api: any Api"
				feature.append(seamFixtureType(named: "C\(index)", declarations: [next]))
			}
			feature.append(seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let first: C0"]))
			try await work.append(namingWork(of: feature))
		}
		// 32 steps for each type, and 8.
		#expect(work == [264, 520, 1_032])
	}

	/// The lattice has `side` times `side` types, each with a place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_namesPlacesInProportionToTheTypes_whenEachTypeOfLatticeHoldsPlace() async throws {
		var work = [Int]()
		for side in [3, 4, 5, 6] {
			try await work.append(namingWork(of: Self.lattice(side: side, holdsPlace: { _, _ in true })))
		}
		#expect(work == [588, 1_268, 2_220, 3_444])
	}

	/// The lattice has `side` times `side` types, and the number of ways to its far corner grows by about four with each side.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_namesPlaceInProportionToTheTypes_whenFarCornerOfLatticeAloneHoldsPlace() async throws {
		var work = [Int]()
		for side in [3, 4, 5, 6] {
			try await work.append(namingWork(of: Self.lattice(side: side, holdsPlace: { $0 + 1 == side && $1 + 1 == side })))
		}
		// 136 times the types, less 272 times the side, and 180: as many as where each type holds a place.
		#expect(work == [588, 1_268, 2_220, 3_444])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Hub` over a lattice of types, each built by the one to its left and the one above it.
	private static func lattice(side: Int, holdsPlace: (_ row: Int, _ column: Int) -> Bool) -> [String] {
		var feature = ["public protocol Api {}"]
		for row in 0..<side {
			for column in 0..<side {
				var declarations = holdsPlace(row, column) ? ["@Instantiated public let api: any Api"] : []
				if column + 1 < side {
					declarations.append("@Instantiated public let right: L\(row)x\(column + 1)")
				}
				if row + 1 < side {
					declarations.append("@Instantiated public let down: L\(row + 1)x\(column)")
				}
				feature.append(seamFixtureType(named: "L\(row)x\(column)", declarations: declarations))
			}
		}
		feature.append(seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let corner: L0x0"]))
		return feature
	}

	/// The work of naming places by their routes in a run over `feature`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func namingWork(of feature: [String]) async throws -> Int {
		let work = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature)], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		return work.recorded.filter { $0.step == .namingPlacesByTheirRoutes }.reduce(0) { $0 + $1.elementCount }
	}
}
