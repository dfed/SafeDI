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

/// The draw of an app whose list lacks modules on the way to a library’s place (`GraphFuzzerModulesNotListedDraw`), each judged by the run of a list
/// of every module. Values aren’t read: the code is the same text.
struct SafeDIToolGraphFuzzerModulesNotListedDrawTests: ~Copyable {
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
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			#expect(GraphFuzzerModulesNotListedDraw.draw(seed: seed) == GraphFuzzerModulesNotListedDraw.draw(seed: seed), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerModulesNotListedDraw.draw(seed:))
		for answer in GraphFuzzerModulesNotListedDraw.Answer.allCases {
			#expect(draws.count { $0.answer == answer } >= 8, "\(answer)")
		}
		let built = draws.filter { $0.answer == .builds }
		for place in GraphFuzzerModulesNotListedDraw.Place.allCases {
			#expect(built.count { draw in draw.notListed.contains { draw.storeys[$0].place == place } } >= 5, "\(place)")
		}
		for isDrawn in [false, true] {
			#expect(built.count { draw in draw.notListed.contains { draw.storeys[$0].isLibraryType == isDrawn } } >= 10, "library type \(isDrawn)")
			#expect(built.count { $0.fillReceivesPrice == isDrawn } >= 10, "price \(isDrawn)")
			#expect(built.count { $0.rootHasMock == isDrawn } >= 10, "mock \(isDrawn)")
			#expect(built.count { $0.isReversed == isDrawn } >= 10, "reversed \(isDrawn)")
			#expect(built.count { ($0.notListed.count > 1) == isDrawn } >= 10, "several \(isDrawn)")
			#expect(built.count { ($0.rootCount > 1) == isDrawn } >= 10, "roots \(isDrawn)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesWhatListOfEveryModuleWrites_inTheFloorsSeeds() async {
		var warned = 0
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerModulesNotListedDraw.draw(seed:)) {
			// Both runs work in one folder, since a `.safedi` file names the files it was made from.
			let directoryName = UUID().uuidString
			let full = await written(by: draw, listsEveryModule: true, in: directoryName)
			let short = await written(by: draw, listsEveryModule: false, in: directoryName)
			if draw.answer == .stops {
				#expect(full.error != nil && short.error != nil, "Seed \(draw.seed)")
				continue
			}
			#expect(full.error == nil && short.error == nil, "Seed \(draw.seed): \(full.error ?? "") \(short.error ?? "")")
			#expect(full.warnings == [], "Seed \(draw.seed)")
			if !short.warnings.isEmpty {
				warned += 1
				#expect(short.files == full.files, "Seed \(draw.seed)")
			} else if !draw.rootHasMock {
				// No place is behind a module that the list lacks, or the code that fills it names none of its types.
				#expect(short.files["App.swift"] == full.files["App.swift"], "Seed \(draw.seed)")
			}
		}
		#expect(warned >= 20, "\(warned)")
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s tests judge.
	private static let floorSeedCount: UInt64 = 80

	private var filesToDelete: [URL]

	/// The app’s code and its `.safedi` file, by name, and its warnings, or the error that the app stops with.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func written(by draw: GraphFuzzerModulesNotListedDraw.Draw, listsEveryModule: Bool, in directoryName: String) async -> (files: [String: Data], warnings: [String], error: String?) {
		do {
			let output = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerModulesNotListedDraw.modules(of: draw, listsEveryModule: listsEveryModule), integration: .moduleInfo, compileVerification: .skipped, fixtureDirectoryName: directoryName, filesToDelete: &filesToDelete)
			let app = try #require(output.modules["App"])
			var files = app.generatedFiles.mapValues { Data($0.utf8) }
			files[".safedi"] = try Data(contentsOf: URL(fileURLWithPath: #require(app.moduleInfoOutputPath)))
			return (files, app.warnings.map(\.formatted), nil)
		} catch {
			return ([:], [], "\(error)")
		}
	}
}
