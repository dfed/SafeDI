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
import SwiftParser
import SwiftSyntax

/// What the generator at the root of a seam's tree emits: the seam's generated initializers, one per tier of
/// `signature`, the narrowest of which builds the tree and calls the seam's own initializer.
struct SeamRoot: Sendable {
	/// The signature of the generated initializer.
	var signature: SeamSignature {
		fixed.signature
	}

	/// The comment the generated `public` declarations' file carries, naming the types they name that SafeDI reads
	/// no declaration of, or `nil` when the run writes none.
	var unreadTypeComment: UnreadTypeComment?
	/// Whether each tier has a plain initializer for people beside the one generated code calls: set only for a seam
	/// this run generates, from its module's configuration (`SeamResolution.generatesPlainDependencyTreeInitializers`).
	/// No signature, call or guard reads it, so no caller depends on another module's setting.
	var generatesPlainInitializers = false
	/// The builders of the initializer that each tier keeps for code people wrote, beside the one that also takes the
	/// builders only the levels of library types that fill places lead to
	/// (`SeamSignature.Builder.leadsOnlyThroughFulfillersLevels`), or `nil` where the seam takes none of those.
	var buildersBesideFulfillersLevels: [BuilderBesideFulfillersLevels]?
	/// The builders of the initializer that each tier keeps for code people wrote that gives a `@Sendable` builder and no plain
	/// one of the same places (`DependencyTreeGenerator.ShapedBuilders.buildersBesidePlainTwins`), or `nil` where it has none.
	var buildersBesidePlainTwins: [BuilderBesideFulfillersLevels]?
	/// The plain families whose places the `@Sendable` builder of their hole type builds too
	/// (`DependencyTreeGenerator.ShapedBuilders.plainKeysServedBySendableBuilder`).
	var plainKeysServedBySendableBuilder = Set<SeamSignature.ScopeEnum.Key>()
	/// The places the tree gives `nil` because the seam's widest initializer can't take a builder for them.
	var placesLeftNil = [DependencyTreeGenerator.PlaceLeftNil]()
	/// The properties of each type of the seam's own tree that start after their siblings, as the signature's values were listed
	/// (`TypeFactsGraph.propertiesStartingLast(in:)`). The bodies of the tree build in this order, so a value that the signature
	/// lists for a place is made before the place. Empty for a seam of another module, whose tree this run doesn't write.
	var propertiesStartingLast = [TypeDescription: [Property: SiblingOrder.Start]]()
	/// Whether this run settled the signature together with all of its module's, and no call of theirs left a place `nil` to settle.
	/// The module's bodies are then made from these seam roots, and its signatures aren't settled a second time
	/// (`DependencyTreeGenerator.bodiesOfLibraries(ofModule:declaring:seeing:calling:)`).
	var isSettledLeavingNoPlaceNil = false
	/// The labels that the seam's own tree declares a value for (`TypeFactsGraph.labelsDeclaredAnew(in:ofLoopOf:)`), until the seams
	/// that call one another are settled and their signatures tell it. Empty for a seam of another module.
	var labelsDeclaredAnew = Set<String>()

	/// A builder of an initializer that is kept beside the one that takes them all.
	struct BuilderBesideFulfillersLevels: Sendable {
		let key: SeamSignature.ScopeEnum.Key
		/// The label each tier takes it under.
		let labelByTier: [AccessLevel: String]
	}

	/// What no step after a seam's signature is settled changes, held once: a seam root is copied wherever a pass hands it
	/// on, and copying the signature's and the routes' storage retained each of them on every copy.
	private let fixed: Fixed

	init(
		signature: SeamSignature,
		unreadTypeComment: UnreadTypeComment? = nil,
		generatesPlainInitializers: Bool = false,
	) {
		fixed = Fixed(signature: signature)
		self.unreadTypeComment = unreadTypeComment
		self.generatesPlainInitializers = generatesPlainInitializers
	}

	/// This root with another signature of its seam.
	func with(signature: SeamSignature) -> SeamRoot {
		var seamRoot = SeamRoot(signature: signature, unreadTypeComment: unreadTypeComment, generatesPlainInitializers: generatesPlainInitializers)
		seamRoot.buildersBesideFulfillersLevels = buildersBesideFulfillersLevels
		seamRoot.buildersBesidePlainTwins = buildersBesidePlainTwins
		seamRoot.plainKeysServedBySendableBuilder = plainKeysServedBySendableBuilder
		seamRoot.placesLeftNil = placesLeftNil
		seamRoot.propertiesStartingLast = propertiesStartingLast
		return seamRoot
	}

	/// The parts of a seam root fixed once it is made (`signature`).
	private final class Fixed: Sendable {
		let signature: SeamSignature

		init(signature: SeamSignature) {
			self.signature = signature
		}
	}

	/// The call of each deferred parameter's autoclosure that an alias the seam declares, keeping the parameter's
	/// label, is bound from, by label. Such an alias is the parameter's only reader – every declaration beneath it
	/// reads the alias – and is bound where inline binds it, in the generated initializer's body, so the parameter is
	/// read there and held in no `LazilyInstantiated`, which the alias's binding would redeclare.
	func autoclosureCallByLabel(of seam: Instantiable) -> [String: String] {
		var callByLabel = [String: String]()
		for dependency in seam.dependencies {
			guard case let .aliased(fulfillingProperty, _, _) = dependency.source,
			      fulfillingProperty.label == dependency.property.label,
			      let parameter = signature.parameters.first(where: { $0.isDeferred && $0.property.label == fulfillingProperty.label })
			else { continue }
			callByLabel[parameter.property.label] = "\(parameter.internalName)()"
		}
		return callByLabel
	}
}
