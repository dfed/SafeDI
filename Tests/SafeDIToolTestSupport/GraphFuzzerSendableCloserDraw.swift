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

/// The draw of a `Sendable` wrapper that closes a cycle on a function the root also calls outside every `@Sendable`
/// function. `Root` (`isRoot: true`) builds `Model` by value and, before or after it, `Screen` through an `Instantiator`;
/// `Model` builds `Screen` through an `Instantiator`; `Screen` may receive `model` only if available and builds `Panel`
/// through an `Instantiator`; `Panel` declares `model` or `lazyModel` as a `SendableLazilyInstantiated` or a `SendableInstantiator`, which
/// closes the cycle on the root's function that builds `Model`, and may build `Model` again through an `Instantiator`. The
/// wrapper takes only a `@Sendable` function, so that function, and every function it calls, is `@Sendable`, as 2.4.5
/// declares them; declared plainly, the tree does not compile. Each declared type's name starts with its seed's prefix
/// (`Draw.prefix`, `C6_Root`), so that the graphs of many seeds compile together; the draw names the types without it.
///
/// The draw takes a stream of its own (`randomSeedMask`) and numbers its own seeds, so no corpus graph changes with it.
///
/// Cost: the ordinary suite judges 128 seeds (`SafeDIToolGraphFuzzerSendableCloserDrawTests`), with its other tests
/// about 10 s of processor time in a debug build.
enum GraphFuzzerSendableCloserDraw {
	/// "SClosers" in ASCII.
	static let randomSeedMask: UInt64 = 0x53436C6F73657273

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Root` declares `screenBuilder` before `model`.
		let rootBuildsScreenFirst: Bool
		/// Whether `Screen` receives `model: Model?` only if available.
		let screenReceivesModel: Bool
		/// `SendableLazilyInstantiated` or `SendableInstantiator`: the wrapper `Panel`'s closing property closes the cycle through.
		let closingWrapper: String
		/// `model` or `lazyModel`: the label of `Panel`'s closing property. Spelled `model`, it is what `Panel`'s `Model`
		/// receives in place of the root's, so the function the wrapper closes on takes it.
		let closingLabel: String
		/// Whether `Panel` builds `Model` again through `modelBuilder: Instantiator<Model>`.
		let panelBuildsModelAgain: Bool

		/// The prefix of every type name the graph declares, which keeps the declarations of two seeds' graphs apart.
		var prefix: String {
			"C\(seed)_"
		}
	}

	/// The draw of `seed`, from the draw's own stream.
	static func draw(forSeed seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			rootBuildsScreenFirst: random.percentChance(50),
			screenReceivesModel: random.percentChance(50),
			closingWrapper: random.percentChance(50) ? "SendableLazilyInstantiated" : "SendableInstantiator",
			closingLabel: random.percentChance(50) ? "model" : "lazyModel",
			panelBuildsModelAgain: random.percentChance(50),
		)
	}

	/// The graph of `seed`: one file per type, `Root` first.
	static func fixture(forSeed seed: UInt64) -> GraphFuzzerFixture {
		let draw = draw(forSeed: seed)
		let prefix = draw.prefix
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")
			let declarations = properties.map { "    \($0.attribute) let \($0.label): \($0.type)" }
			return (["\(attribute) public final class \(prefix)\(name): Instantiable, @unchecked Sendable {"] + declarations + [
				"    public init(\(parameters)) { \(assignments) }",
				"}",
			]).joined(separator: "\n") + "\n"
		}
		let model = (attribute: "@Instantiated", label: "model", type: "\(prefix)Model")
		let screenBuilder = (attribute: "@Instantiated", label: "screenBuilder", type: "Instantiator<\(prefix)Screen>")
		let receivedModel = (attribute: "@Received(onlyIfAvailable: true)", label: "model", type: "\(prefix)Model?")
		let panelBuilder = (attribute: "@Instantiated", label: "panelBuilder", type: "Instantiator<\(prefix)Panel>")
		let closingModel = (attribute: "@Instantiated", label: draw.closingLabel, type: "\(draw.closingWrapper)<\(prefix)Model>")
		let modelBuilder = (attribute: "@Instantiated", label: "modelBuilder", type: "Instantiator<\(prefix)Model>")
		return GraphFuzzerFixture(seed: seed, swiftFileContent: [
			type("Root", attribute: "@Instantiable(isRoot: true)", draw.rootBuildsScreenFirst ? [screenBuilder, model] : [model, screenBuilder]),
			type("Screen", (draw.screenReceivesModel ? [receivedModel] : []) + [panelBuilder]),
			type("Panel", [closingModel] + (draw.panelBuildsModelAgain ? [modelBuilder] : [])),
			type("Model", [screenBuilder]),
		])
	}
}
