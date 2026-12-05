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

/// What a fill of a case nested by type reads of the caller's scope through the root dispatcher (see
/// `ScopeGeneratorUnderConstruction.callerReads(of:child:)`).
struct FillCallerReads: Sendable {
	/// Each form the fill's tree reads of such a label, as a dependency the fill receives: required where the tree
	/// requires it, else only if available.
	var dependencies = [Dependency]()
	/// Those of `dependencies` received only if available that no declaration enclosing the call binds.
	var unavailableProperties = Set<Property>()
	/// The parameter the fill takes for each such label.
	var parameterByLabel = [String: SeamSignature.Hole.Field]()
	/// What the root dispatcher passes the parameter of each such label, where the caller does not build it later.
	var argumentByLabel = [String: ArgumentSource]()
	/// What the root dispatcher hands of each label the fill takes as a `SendableLazilyInstantiated` memo some route hands
	/// it (`Scope.Fill.labelsHandedAsMemo`), by the memo the fill takes (`SeamSignature.Hole.Field.memoProperty`): the
	/// caller's declaration of that wrapper, or one made of the caller's value, so the fill's tree reads the caller's own
	/// wrapper where it reads the wrapper, as inline.
	var memoArgumentByMemo = [Property: ArgumentSource]()
	/// The scope value the inner seam handed the fill, which a place inside its tree, or a call there that passes one up,
	/// carries (`SeamHoles.innerScope(at:innerKey:)`): the fill takes it as a parameter, and each dispatcher that leads to
	/// it passes it on from the root dispatcher's own parameter.
	var innerScopeParameters = [SeamSignature.Hole.Field]()
	/// The property the caller's mock root binds for each caller's own value the fill reads from that binding, by label
	/// (`Scope.Fill.mockRootBindingByLabel`): the fill binds the label to the name the mock spells for the property
	/// (`FillPlaceBindings.rootBindingNames`).
	var mockRootBindingByLabel = [String: Property]()
}
