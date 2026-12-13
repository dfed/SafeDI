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

	/// How the seam's tree hands each inner seam's enum up from a call whose case is in an enum nested by type. Only
	/// the generation of the seam's own tree reads them, so no signature holds them and no module info file stores
	/// them: a root read from a file, and a root a seam is called through before its signature is computed, have none.
	var callRoutes: [SeamSignature.CallRoute] {
		fixed.callRoutes
	}

	/// The member call each step of the route to each of the seam's own sites makes, in the route's order
	/// (`SeamSignature.Hole.RouteStep.Member`). As `callRoutes`, only the generation of the seam's own tree reads them, so
	/// no signature holds them and no module info file stores them.
	var routeMembersBySite: [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]] {
		fixed.routeMembersBySite
	}

	/// Each scope enum's cases by name, by the enum's seam and then its nested type (`SeamHoles.scopeEnumCases(of:)`).
	var scopeEnumCasesBySeam: [TypeDescription: [TypeDescription: [String: SeamSignature.ScopeEnum.Case]]] {
		fixed.scopeEnumCasesBySeam
	}

	/// The comment the generated `public` declarations' file carries, naming the types they name that SafeDI reads
	/// no declaration of, or `nil` when the run writes none.
	var unreadTypeComment: UnreadTypeComment?
	/// Whether each tier has a plain initializer for people beside the one generated code calls: set only for a seam
	/// this run generates, from its module's configuration (`SeamResolution.generatesPlainDependencyTreeInitializers`).
	/// No signature, call or guard reads it, so no caller depends on another module's setting.
	var generatesPlainInitializers = false
	/// The path of each of the seam's own sites, in the order the seam's tree reaches them, a site's key (`SeamSiteID`)
	/// being its position (`SeamBuilderParameters.HolesAndPlaces.sitePathsInWalkOrder`). As `callRoutes`, only the
	/// generation of the seam's own tree reads it, so no signature holds it and no module info file stores it.
	var sitePathsInWalkOrder = [[Property]]()

	/// What no step after a seam's signature is settled changes, held once: a seam root is copied wherever a pass hands it
	/// on, and copying the signature's and the routes' storage retained each of them on every copy.
	private let fixed: Fixed

	init(
		signature: SeamSignature,
		callRoutes: [SeamSignature.CallRoute],
		routeMembersBySite: [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]],
		unreadTypeComment: UnreadTypeComment? = nil,
		generatesPlainInitializers: Bool = false,
		sitePathsInWalkOrder: [[Property]] = [],
	) {
		fixed = Fixed(signature: signature, callRoutes: callRoutes, routeMembersBySite: routeMembersBySite)
		self.unreadTypeComment = unreadTypeComment
		self.generatesPlainInitializers = generatesPlainInitializers
		self.sitePathsInWalkOrder = sitePathsInWalkOrder
	}

	/// The parts of a seam root fixed once it is made (`signature`, `callRoutes`, `routeMembersBySite`,
	/// `scopeEnumCasesBySeam`).
	private final class Fixed: Sendable {
		let signature: SeamSignature
		let callRoutes: [SeamSignature.CallRoute]
		let routeMembersBySite: [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]]
		/// Each scope enum's cases by name, by the enum's seam and then its nested type, found once per seam root, never per
		/// call that fills a hole (`SeamHoles.scopeEnumCases(of:)`). It lives as long as this object, which every copy of the
		/// seam root shares, so a module run holds one index per seam root: its size is the cases of the enums its
		/// signature names.
		let scopeEnumCasesBySeam: [TypeDescription: [TypeDescription: [String: SeamSignature.ScopeEnum.Case]]]

		init(signature: SeamSignature, callRoutes: [SeamSignature.CallRoute], routeMembersBySite: [SeamSignature.Hole.Site: [SeamSignature.Hole.RouteStep.Member?]]) {
			self.signature = signature
			self.callRoutes = callRoutes
			self.routeMembersBySite = routeMembersBySite
			scopeEnumCasesBySeam = SeamHoles.scopeEnumCases(of: signature.scopeEnums)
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
