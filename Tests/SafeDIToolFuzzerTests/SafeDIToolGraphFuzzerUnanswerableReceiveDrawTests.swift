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
@testable import SafeDIToolTestSupport

/// The base corpus's draw of a receive only if available that no type of a production root's world answers, of a label
/// a cycle member forwards and another type renames only if available (`addingUnanswerableReceiveSharingRenamedLabel`).
/// Counted, the receive left the function that builds `UaRename` no parameter for its rename, which refused `UaRoot`,
/// which 2.4.5 generates. The corpora draw no `UaRoot` (`drawsUnanswerableReceiveSharingRenamedLabel`), so these tests
/// switch the draw on.
struct SafeDIToolGraphFuzzerUnanswerableReceiveDrawTests {
	@Test
	func baseCorpus_drawsUnanswerableReceiveSharingRenamedLabel_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawnSeeds = [UInt64]()
		var readerReceivesFirst = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsUnanswerableReceiveSharingRenamedLabel.withValueInItsOwnFrame(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_UaRoot") else { continue }
			drawnSeeds.append(seed)
			if let receive = source.range(of: "let uaValue: S\(seed)_UaOther?"), let builder = source.range(of: "let uaForwardBuilder: Instantiator<S\(seed)_UaForward>", options: .backwards), receive.lowerBound < builder.lowerBound {
				readerReceivesFirst += 1
			}
		}
		#expect(drawnSeeds.count == 309)
		#expect(readerReceivesFirst == 165)
	}

	@Test(arguments: [UInt64(18), 63])
	func generate_acceptsUaRootAndCompiles_whenReceiveOnlyIfAvailableNoTypeAnswersSharesALabelARenameReads(seed: UInt64) async throws {
		// The first two seeds of the draw, whose `UaRoot` is declared in `F020.swift`. The tool generates `UaRoot`'s code,
		// which 2.4.5 generates too, and every generated file compiles. Counting `UaReader`'s
		// `uaValue`, which no type answers, leaves the function that builds `UaRename` no parameter for its rename, which
		// refuses `UaRoot`, and the generation throws.
		let fixture = GraphFuzzerGenerator.$drawsUnanswerableReceiveSharingRenamedLabel.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_UaRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.dependencyTreeFiles["F020+SafeDI.swift"] == Self.expectedRootFiles[seed])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_acceptsTenOrMoreUaRoots_whenTheFirstSixteenGraphsOfTheDrawAreGenerated() async {
		// The floor beside the pin: the tool accepts `UaRoot` in ten or more of the first sixteen graphs that draw it, so
		// the draw stands in for unit tests. A graph the tool rejects for a reason of the rest of its corpus graph (seed
		// 142's root receives a builder nothing declares) counts as not accepted. Without the fix, each is refused.
		var accepted = 0
		var tried = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) where tried < 16 {
			let fixture = GraphFuzzerGenerator.$drawsUnanswerableReceiveSharingRenamedLabel.withValueInItsOwnFrame(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_UaRoot") else { continue }
			tried += 1
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			// The compiled roll above covers the code; the floor counts what the tool accepts.
			guard let output = try? await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true) else { continue }
			if output.dependencyTreeFiles.values.contains(where: { $0.contains("extension S\(seed)_UaRoot ") }) {
				accepted += 1
			}
		}
		#expect(tried == 16)
		#expect(accepted >= 10)
	}

	/// The code the tool generates for `UaRoot`, by seed: `F020.swift`'s.
	private static let expectedRootFiles: [UInt64: String] = [
		18: """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension S18_UaRoot {
		    public convenience init() {
		        func __safeDI_uaHolderBuilder() -> S18_UaHolder {
		            let uaReaderBuilder = Instantiator<S18_UaReader>(__safeDI_uaReaderBuilder)
		            return S18_UaHolder(uaReaderBuilder: uaReaderBuilder)
		        }
		        func __safeDI_uaReaderBuilder() -> S18_UaReader {
		            let uaForwardBuilder = Instantiator<S18_UaForward> {
		                __safeDI_uaForwardBuilder(uaValue: $0)
		            }
		            return S18_UaReader(uaValue: nil, uaForwardBuilder: uaForwardBuilder)
		        }
		        func __safeDI_uaForwardBuilder(uaValue: S18_UaHolder) -> S18_UaForward {
		            let uaRename: S18_UaRename = __safeDI_uaRename(uaValue: uaValue)
		            return S18_UaForward(uaRename: uaRename, uaValue: uaValue)
		        }
		        func __safeDI_uaRename(uaValue: S18_UaHolder?) -> S18_UaRename {
		            let uaLazyHolder = LazilyInstantiated<S18_UaHolder>(__safeDI_uaHolderBuilder)
		            let uaValueAlias: S18_UaHolder? = uaValue // Declared as S18_UaRename.uaValueAlias
		            return S18_UaRename(uaLazyHolder: uaLazyHolder, uaValueAlias: uaValueAlias)
		        }
		        let uaHolderBuilder = Instantiator<S18_UaHolder>(__safeDI_uaHolderBuilder)
		        func __safeDI_uaEntryBuilder() -> S18_UaEntry {
		            let uaForwardBuilder = Instantiator<S18_UaForward> {
		                __safeDI_uaForwardBuilder(uaValue: $0)
		            }
		            return S18_UaEntry(uaForwardBuilder: uaForwardBuilder)
		        }
		        let uaEntryBuilder = Instantiator<S18_UaEntry>(__safeDI_uaEntryBuilder)
		        self.init(uaHolderBuilder: uaHolderBuilder, uaEntryBuilder: uaEntryBuilder)
		    }
		}
		""",
		63: """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension S63_UaRoot {
		    public convenience init() {
		        func __safeDI_uaHolderBuilder() -> S63_UaHolder {
		            let uaReaderBuilder = Instantiator<S63_UaReader>(__safeDI_uaReaderBuilder)
		            return S63_UaHolder(uaReaderBuilder: uaReaderBuilder)
		        }
		        func __safeDI_uaReaderBuilder() -> S63_UaReader {
		            let uaForwardBuilder = Instantiator<S63_UaForward> {
		                __safeDI_uaForwardBuilder(uaValue: $0)
		            }
		            return S63_UaReader(uaForwardBuilder: uaForwardBuilder, uaValue: nil)
		        }
		        func __safeDI_uaForwardBuilder(uaValue: S63_UaHolder) -> S63_UaForward {
		            let uaRename: S63_UaRename = __safeDI_uaRename(uaValue: uaValue)
		            return S63_UaForward(uaValue: uaValue, uaRename: uaRename)
		        }
		        func __safeDI_uaRename(uaValue: S63_UaHolder?) -> S63_UaRename {
		            let uaValueAlias: S63_UaHolder? = uaValue // Declared as S63_UaRename.uaValueAlias
		            let uaLazyHolder = LazilyInstantiated<S63_UaHolder>(__safeDI_uaHolderBuilder)
		            return S63_UaRename(uaValueAlias: uaValueAlias, uaLazyHolder: uaLazyHolder)
		        }
		        let uaHolderBuilder = Instantiator<S63_UaHolder>(__safeDI_uaHolderBuilder)
		        func __safeDI_uaEntryBuilder() -> S63_UaEntry {
		            let uaForwardBuilder = Instantiator<S63_UaForward> {
		                __safeDI_uaForwardBuilder(uaValue: $0)
		            }
		            return S63_UaEntry(uaForwardBuilder: uaForwardBuilder)
		        }
		        let uaEntryBuilder = Instantiator<S63_UaEntry>(__safeDI_uaEntryBuilder)
		        self.init(uaHolderBuilder: uaHolderBuilder, uaEntryBuilder: uaEntryBuilder)
		    }
		}
		""",
	]
}
