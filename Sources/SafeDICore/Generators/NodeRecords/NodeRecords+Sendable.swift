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

extension NodeRecords {
	/// Claims a node built in a `@Sendable` function of its own: a `SendableInstantiator`, erased or not, or a
	/// `SendableLazilyInstantiated`. Its record is its type's initializer's
	/// (`builtByInitializerRecord(of:variant:in:unavailableProperties:lazilyInstantiatedInstanceProperties:construction:typeFunctionReturns:typesDeclaredEscaping:children:lineEnd:)`),
	/// marked `@Sendable`. Only the wrapper's own place carries the mark: a place built inside its function keeps a plain
	/// record, as the tree's does, and the engine marks the functions the `@Sendable` one captures from where they are
	/// placed. A production body has one variant per node whatever function encloses it.
	static func sendableClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> NodeRecordClaim? {
		switch world.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			NodeRecordClaim(kind: .sendable, discharges: [.sendable])
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			nil
		}
	}

	/// The refusals of the wrapper `declaration` is built in that its wrapper's kind discharges (`sendableClaim(of:in:)`,
	/// `erasedClaim(of:in:)`, `lazyClaim(of:in:)`): what another kind discharges where it claims the node first and makes a
	/// record of its type's initializer, which reads the wrapper, its erasure and its `@Sendable` mark of the node
	/// (`builtByInitializerRecord`).
	static func wrapperRefusalsDischarged(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Set<NodeRecordRefusal> {
		(sendableClaim(of: declaration, in: world) ?? erasedClaim(of: declaration, in: world) ?? lazyClaim(of: declaration, in: world))?.discharges ?? []
	}
}
