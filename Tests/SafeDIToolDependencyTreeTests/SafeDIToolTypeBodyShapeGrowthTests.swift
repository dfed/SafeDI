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

/// How laying out a production root from the module’s bodies of types grows in the shapes that once made the facts of a root grow
/// faster than its types: loops that a `Sendable` builder ends, routes that double with each layer, and one label that many types
/// declare.
struct SafeDIToolTypeBodyShapeGrowthTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheChain_whenEachTypeBuildsTheOneAboveAndASendableBuilderEndsTheChain() async throws {
		// Each link builds the one above it again, so every link is in one loop, which the tail closes by a function that must
		// be `Sendable`: that answer reaches every link. Each link receives `session`, so each has a row that the loop’s other
		// links hand on.
		try await TypeBodyWork.expectLinear(inSizes: (12, 24, 48), taking: TypeBodyWork.steps, filesToDelete: &filesToDelete) { linkCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let link0Builder: Instantiator<Link0>"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Tail", isFinalClass: true, declarations: ["@Received let session: Session", "@Instantiated let link\(linkCount - 1)Builder: Instantiator<Link\(linkCount - 1)>"]),
			] + (0..<linkCount).map { link in
				seamFixtureType(
					named: "Link\(link)",
					isFinalClass: true,
					declarations: ["@Received let session: Session"]
						+ (link > 0 ? ["@Instantiated let link\(link - 1)Builder: Instantiator<Link\(link - 1)>"] : [])
						+ [link + 1 < linkCount ? "@Instantiated let link\(link + 1)Builder: Instantiator<Link\(link + 1)>" : "@Instantiated let tailBuilder: SendableInstantiator<Tail>"],
				)
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheLayers_whenEachLayerBuildsTheNextTwice() async throws {
		// The routes double with each layer, and the types and what they receive do not.
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 12), taking: TypeBodyWork.steps, filesToDelete: &filesToDelete, of: Self.layersBuildingTheNextTwice)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheDeclarations_whenManyTypesDeclareTheLabelOneReaderReceivesUnderAnotherName() async throws {
		try await TypeBodyWork.expectLinear(inSizes: (8, 16, 32), taking: TypeBodyWork.steps, filesToDelete: &filesToDelete) { featureCount in
			Self.featuresDeclaringOneLabel(count: featureCount) { $0 == 0 }
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheDeclarations_whenEachTypeDeclaringTheLabelHasAReaderThatReceivesItUnderAnotherName() async throws {
		try await TypeBodyWork.expectLinear(inSizes: (8, 16, 32), taking: TypeBodyWork.steps, filesToDelete: &filesToDelete) { featureCount in
			Self.featuresDeclaringOneLabel(count: featureCount) { _ in true }
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_doesNoWorkForLoops_whenEachLayerBuildsTheNextTwiceAndNoTypeIsBuiltAgain() async throws {
		// The second app adds a root whose two types each hold the other’s builder, so the step counts work where a loop is.
		let withoutLoop = try await TypeBodyWork.counts(ofSizes: [8], filesToDelete: &filesToDelete, in: Self.layersBuildingTheNextTwice)
		let withLoop = try await TypeBodyWork.counts(ofSizes: [8], filesToDelete: &filesToDelete) { layerCount in
			Self.layersBuildingTheNextTwice(layerCount: layerCount) + [
				seamFixtureType(named: "OtherRoot", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let homeBuilder: Instantiator<Home>", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Home", isFinalClass: true, declarations: ["@Received let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let homeBuilder: Instantiator<Home>"]),
			]
		}
		#expect(withoutLoop[8][.writingLoopsOfRoot] == 0)
		#expect(withLoop[8][.writingLoopsOfRoot] > 0)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root that holds `session` and the first of `layerCount` layers, each of which receives `session` and builds the next
	/// layer twice.
	private static func layersBuildingTheNextTwice(layerCount: Int) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let layer: Layer0"]),
			seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
		] + (0..<layerCount).map { layer in
			seamFixtureType(
				named: "Layer\(layer)",
				isFinalClass: true,
				declarations: ["@Received let session: Session"]
					+ (layer + 1 < layerCount ? ["first", "second"].map { "@Instantiated let \($0): Layer\(layer + 1)" } : []),
			)
		}
	}

	/// A root of `count` features, each of which declares `model` with a type of its own. Those for which `hasReader` holds
	/// build a reader that receives their `model` as `item`, only if it is available.
	private static func featuresDeclaringOneLabel(count: Int, hasReader: (Int) -> Bool) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let feature\($0): Feature\($0)" }),
		] + (0..<count).flatMap { feature in
			[
				seamFixtureType(named: "Feature\(feature)", isFinalClass: true, declarations: ["@Instantiated let model: Model\(feature)"] + (hasReader(feature) ? ["@Instantiated let reader: Reader\(feature)"] : [])),
				seamFixtureType(named: "Model\(feature)", isFinalClass: true, declarations: []),
			] + (hasReader(feature) ? [
				seamFixtureType(named: "Reader\(feature)", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"model\", ofType: Model\(feature).self, onlyIfAvailable: true) let item: Model\(feature)?"]),
			] : [])
		}
	}
}
