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

/// The "Sendable builder rename" draw: an only-if-available rename read in a `@Sendable` builder whose body declares the
/// renamed label after the reader, beside the root's own reader, which reads the root's declaration. `SendRenameRoot`, a
/// root, declares `sendRenameCache: SendRenameCache`, then `sendRenameStore: SendRenameStore`, and, before or after the
/// store, `SendRenameSession`, built through a `SendableInstantiator` or, half the time, a `SendableLazilyInstantiated`.
/// `SendRenameSession` declares `sendRenameStore` and `sendRenameCache`; `SendRenameStore` receives `sendRenameCache` only
/// if available, so each body builds its cache first; and `SendRenameCache` renames `sendRenameStore` only if available.
/// The four types are `Sendable`, as a `@Sendable` builder of them requires. 2.4.5 binds the session's rename to `nil`
/// and the root's to the root's store; a type key that read the root's store in the session's `@Sendable` function,
/// where no call provides the label, refused the root.
///
/// The draw takes a stream and seed numbering of its own (`randomSeedMask`), so no corpus graph changes with it. Its test
/// is `SafeDIToolGraphFuzzerSendableBuilderRenameDrawTests`.
///
/// Cost: the ordinary suite judges 100 seeds (`SafeDIToolGraphFuzzerSendableBuilderRenameDrawTests`), with its other
/// tests about 5 s of processor time in a debug build.
enum GraphFuzzerSendableBuilderRenameDraw {
	static let randomSeedMask: UInt64 = 0x53656E6452656E61

	/// One seed's draw.
	struct Draw: Equatable, Sendable {
		let seed: UInt64
		/// Whether `SendRenameRoot` builds its session through a `SendableLazilyInstantiated`, rather than a
		/// `SendableInstantiator`.
		let buildsSessionLazily: Bool
		/// Whether `SendRenameRoot` declares its session after its store, rather than between its cache and its store.
		let declaresSessionAfterStore: Bool

		/// The root's property that builds the session.
		var sessionDeclaration: String {
			buildsSessionLazily
				? "@Instantiated let sendRenameSession: SendableLazilyInstantiated<SendRenameSession>"
				: "@Instantiated let sendRenameSessionBuilder: SendableInstantiator<SendRenameSession>"
		}

		/// The graph's files, each named after the type it declares.
		var swiftFileContentByFilePath: [String: String] {
			var rootDeclarations = [
				"@Instantiated let sendRenameCache: SendRenameCache",
				"@Instantiated let sendRenameStore: SendRenameStore",
			]
			rootDeclarations.insert(sessionDeclaration, at: declaresSessionAfterStore ? 2 : 1)
			return [
				"SendRenameRoot.swift": seamFixtureType(named: "SendRenameRoot", isRoot: true, isFinalClass: true, declarations: rootDeclarations, conformances: ", Sendable"),
				"SendRenameSession.swift": seamFixtureType(named: "SendRenameSession", isFinalClass: true, declarations: ["@Instantiated let sendRenameStore: SendRenameStore", "@Instantiated let sendRenameCache: SendRenameCache"], conformances: ", Sendable"),
				"SendRenameStore.swift": seamFixtureType(named: "SendRenameStore", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let sendRenameCache: SendRenameCache?"], conformances: ", Sendable"),
				"SendRenameCache.swift": seamFixtureType(named: "SendRenameCache", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "sendRenameStore", ofType: SendRenameStore.self, onlyIfAvailable: true) let sendRenameStoreIfAny: SendRenameStore?"#], conformances: ", Sendable"),
			]
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let buildsSessionLazily = random.percentChance(50)
		let declaresSessionAfterStore = random.percentChance(50)
		return Draw(seed: seed, buildsSessionLazily: buildsSessionLazily, declaresSessionAfterStore: declaresSessionAfterStore)
	}
}
