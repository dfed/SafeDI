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

/// The caller each call of a world is reached from, for the reads its fills make of the caller's scope: per variant, since
/// the declarations above a call are the one thing two routes to it can differ in.
struct FillCallerSources {
	init(world: TypeFactsGraph) {
		GenerationWork.record(world.variantCount, by: .findingCallersOfVariants)
		self.world = world
		var callerByVariant = [VariantID?](repeating: nil, count: world.variantCount)
		for caller in 0..<Int32(world.variantCount) {
			for callee in world.calls(of: caller) where callerByVariant[Int(callee)] == nil {
				callerByVariant[Int(callee)] = caller
			}
		}
		self.callerByVariant = callerByVariant
	}

	/// Whether the nearest declaration of `property`'s label, where `call`, reached as `variant`, declares its fills, binds
	/// `property` and is not being built: one of the call's own
	/// children, else the nearest declaration of the scopes that enclose it (a property one of them builds, else one its type
	/// receives or forwards), where the declaration on the route to the call is being built. What the call's type receives
	/// is what its caller hands it, not a declaration where it declares its fills.
	func binds(_ property: Property, whereCallDeclaresFills call: DeclarationID, variant: VariantID) -> Bool {
		// Each scope from the call up to the root, the variant it is reached as, and the declaration of it on the route to the
		// call, which is being built.
		let scopes = sequence(first: (binder: call, variant: variant, builtDeclaration: DeclarationID?.none)) { binder, variant, _ in
			callerByVariant[Int(variant)].map { caller in (binder: world.declaration(of: caller), variant: caller, builtDeclaration: binder) }
		}
		return scopes.lazy.compactMap { binder, _, builtDeclaration -> Bool? in
			if let (declaration, declared) = world.edges(from: binder).lazy.filter({ world.construction(of: $0) != .fill }).compactMap({ declaration in world.property(of: declaration).map { (declaration, $0) } }).first(where: { $0.1.label == property.label }) {
				declaration != builtDeclaration && CycleParameter.forms(providedBy: declared).contains(property)
			} else if binder != call, let declared = world.scope(of: binder).instantiable.dependencies.lazy.map(\.property).first(where: { $0.label == property.label }) {
				CycleParameter.forms(providedBy: declared).contains(property)
			} else {
				nil
			}
		}.first ?? false
	}

	// MARK: Private

	private let world: TypeFactsGraph
	/// The variant that calls each variant; `nil` for the root's.
	private let callerByVariant: [VariantID?]
}
