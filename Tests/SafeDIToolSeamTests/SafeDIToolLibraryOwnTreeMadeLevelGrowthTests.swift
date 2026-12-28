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

/// How the work grows of library types that enter a loop at two of its types, whose types make the levels of the
/// caller’s builders that one way in hands them none of (`TypeBody.MadeLevel`).
struct SafeDIToolLibraryOwnTreeMadeLevelGrowthTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLibraryTypes_whenEachEntersLoopAtTwoTypes() async throws {
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 16), moduleName: "Feature", filesToDelete: &filesToDelete) { Self.libraries($0, typesPerLoop: 2) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheLoop_whenLibraryTypeEntersOneLoopAtTwoTypes() async throws {
		// `Album0` makes the level of `Page0_1`, which holds that of `Page0_2` and so on around the loop.
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 16), moduleName: "Feature", filesToDelete: &filesToDelete) { Self.libraries(1, typesPerLoop: $0) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheChain_whenLevelReachesAnActorThroughEachTypeOfTheChain() async throws {
		// Each `Page` hands on the level of the engine, which the initializer of `Cache` takes in the end.
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 16), moduleName: "Feature", filesToDelete: &filesToDelete) { size in
			["public protocol Engine: AnyObject {}", Self.type("Motor", ["@Instantiated public let engine: any Engine"])]
				+ (0..<size).map { Self.type("Page\($0)", ["@Instantiated public let next: \($0 == size - 1 ? "Cache" : "Page\($0 + 1)")"]) }
				+ [Self.type("Cache", ["@Instantiated public let motorBuilder: Instantiator<Motor>"]).replacingOccurrences(of: "public final class", with: "public actor")]
				+ [Self.type("Library", isLibraryType: true, ["@Instantiated public let page0Builder: Instantiator<Page0>"])]
		}
	}

	/// Each `Cache` builds the library type again, and takes its level from a closure that reads it with the note.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheActors_whenEachBuildsTheLibraryTypeAgain() async throws {
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 16), moduleName: "Feature", filesToDelete: &filesToDelete) { size in
			["public protocol Engine: AnyObject {}", "public final class Note { public init() {} }"]
				+ (0..<size).map { Self.type("Cache\($0)", isLibraryType: true, ["@Instantiated public let engine: any Engine", "@Instantiated public let libraryBuilder: Instantiator<Library>"]).replacingOccurrences(of: "public final class", with: "public actor") }
				+ [Self.type("Library", isLibraryType: true, ["@Forwarded public let note: Note"] + (0..<size).map { "@Instantiated public let cache\($0): Cache\($0)" })]
		}
	}

	/// Every type from the middle of the chain on closes a loop at the type in the middle, whose level the library reaches
	/// through half of the chain.
	@Test(arguments: [("Instantiator", [17, 35, 71]), ("SendableInstantiator", [29, 61, 125])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkLinearInTheTypes_whenEachTypeOfTheLoopClosesIt(closingBuilder: String, levelsRead: [Int]) async throws {
		let work = try await TypeBodyWork.counts(ofSizes: [4, 8, 16], moduleName: "Feature", filesToDelete: &filesToDelete) { size in
			var types = ["public protocol Engine: AnyObject {}", Self.type("Motor", ["@Instantiated public let engine: any Engine"])]
			for index in 0..<size {
				var declarations = ["@Instantiated public let motor: Motor"]
				if index < size - 1 {
					declarations.append("@Instantiated public let next: Page\(index + 1)")
				}
				if index >= size / 2 {
					declarations.append("@Instantiated public let again\(index)Builder: \(closingBuilder)<Page\(size / 2)>")
				}
				types.append(Self.type("Page\(index)", declarations))
			}
			return types + [Self.type("Library", isLibraryType: true, ["@Instantiated public let page0Builder: Instantiator<Page0>"])]
		}

		#expect([4, 8, 16].map { work[$0][.answeringReadsFromAbove] } == levelsRead)
	}

	// MARK: Shape

	/// Library types that each build the first two types of a loop of their own of `typesPerLoop` types, whose first type leads
	/// to an open place.
	private static func libraries(_ count: Int, typesPerLoop: Int) -> [String] {
		func name(_ loop: Int, _ index: Int) -> String {
			index == 0 ? "Album\(loop)" : "Page\(loop)_\(index)"
		}
		return ["public protocol Engine: AnyObject {}", type("Motor", ["@Instantiated public let engine: any Engine"])] + (0..<count).flatMap { loop in
			(0..<typesPerLoop).map { index in
				let next = name(loop, (index + 1) % typesPerLoop)
				let label = next.lowercased()
				return type(name(loop, index), [index == typesPerLoop - 1 ? "@Instantiated public let \(label)Builder: Instantiator<\(next)>" : "@Instantiated public let \(label): \(next)"] + (index == 0 ? ["@Instantiated public let motor: Motor"] : []))
			} + [type("Library\(loop)", isLibraryType: true, [0, 1].map { "@Instantiated public let \(name(loop, $0).lowercased())Builder: Instantiator<\(name(loop, $0))>" })]
		}
	}

	private static func type(_ name: String, isLibraryType: Bool = false, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isSeam: isLibraryType, isFinalClass: true, declarations: declarations)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
