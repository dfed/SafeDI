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

/// The draw of a call of another module's public mock built inside a mock's `@Sendable` cycle function. `Feed` declares
/// `Badge` (`generateMock: .public`), which takes no overrides. `App`'s `Root` (`generateMock: .public`) builds `Panel`
/// through a `SendableInstantiator`, and `Panel` builds itself again the same way, so its function is `@Sendable` and
/// takes the places its cycle enters; `Panel` builds `Badge` by value, through an `Instantiator` or through a
/// `SendableInstantiator`. Each of `Badge`, `Panel` and `Root` may take a parameter with a default value, which makes the
/// node's function take the places too. The closure that overrides `Badge`'s call is `@Sendable` in `Panel`'s
/// configuration, and the function that builds `Badge` takes it as such; taken as a plain closure with the places, it
/// is not `Sendable`, and the mock does not compile. Each declared type's name starts with its seed's prefix
/// (`Draw.prefix`, `P6_Root`).
///
/// The draw takes a stream of its own (`randomSeedMask`) and numbers its own seeds, so no corpus graph changes with it.
enum GraphFuzzerSendableLoopPublicCallDraw {
	/// "SLoopPub" in ASCII.
	static let randomSeedMask: UInt64 = 0x534C6F6F70507562

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Badge`'s initializer takes `stamp: Stamp = Stamp()`.
		let badgeTakesDefault: Bool
		/// Whether `Panel`'s initializer takes `stamp: Stamp = Stamp()`.
		let panelTakesDefault: Bool
		/// Whether `Root`'s initializer takes `stamp: Stamp = Stamp()`.
		let rootTakesDefault: Bool
		/// How `Panel` builds `Badge`: `Badge` by value, `Instantiator<Badge>` or `SendableInstantiator<Badge>`.
		let badgeForm: String

		/// The prefix of every type name the graph declares, which keeps the declarations of two seeds' graphs apart.
		var prefix: String {
			"P\(seed)_"
		}
	}

	/// The forms `Panel` builds `Badge` in, as `Draw.badgeForm` spells them.
	static let badgeForms = ["value", "Instantiator", "SendableInstantiator"]

	/// The draw of `seed`, from the draw's own stream.
	static func draw(forSeed seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			badgeTakesDefault: random.percentChance(50),
			panelTakesDefault: random.percentChance(50),
			rootTakesDefault: random.percentChance(50),
			badgeForm: badgeForms[Int(random.next() % UInt64(badgeForms.count))],
		)
	}

	/// The graph of `seed`: `Feed`, then `App`, which depends on it.
	static func modules(forSeed seed: UInt64) -> [ModuleFixture] {
		let draw = draw(forSeed: seed)
		let prefix = draw.prefix
		let stamp = "stamp: \(prefix)Stamp = \(prefix)Stamp()"
		let feed = """
		import SafeDI

		public final class \(prefix)Stamp: Sendable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class \(prefix)Badge: Instantiable {
		    init(\(draw.badgeTakesDefault ? stamp : "")) {}
		}

		"""
		let badgeType = draw.badgeForm == "value" ? "\(prefix)Badge" : "\(draw.badgeForm)<\(prefix)Badge>"
		let badgeLabel = draw.badgeForm == "value" ? "badge" : "badgeBuilder"
		let panelParameters = ["panelBuilder: SendableInstantiator<\(prefix)Panel>", "\(badgeLabel): \(badgeType)"] + (draw.panelTakesDefault ? [stamp] : [])
		let rootParameters = ["panelBuilder: SendableInstantiator<\(prefix)Panel>"] + (draw.rootTakesDefault ? [stamp] : [])
		let app = """
		import Feed
		import SafeDI

		@Instantiable(generateMock: .public)
		public final class \(prefix)Root: Instantiable {
		    public init(\(rootParameters.joined(separator: ", "))) {
		        self.panelBuilder = panelBuilder
		    }

		    @Instantiated let panelBuilder: SendableInstantiator<\(prefix)Panel>
		}

		@Instantiable
		public final class \(prefix)Panel: Instantiable, @unchecked Sendable {
		    public init(\(panelParameters.joined(separator: ", "))) {
		        self.panelBuilder = panelBuilder
		        self.\(badgeLabel) = \(badgeLabel)
		    }

		    @Instantiated let panelBuilder: SendableInstantiator<\(prefix)Panel>
		    @Instantiated let \(badgeLabel): \(badgeType)
		}

		"""
		return [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Badge.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": app], dependencies: ["Feed"]),
		]
	}
}
