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

/// A mock root's node built in a `@Sendable` function of its own: a `SendableInstantiator`, erased or not, or a
/// `SendableLazilyInstantiated`. The function cannot capture the overrides, which are not `Sendable`, nor be handed them,
/// so its override is read into a local bound just before the function, which the function captures, as the walk writes
/// it (`ScopeGenerator.SendableOverrideExtractor`): the node's whole configuration, `<function>__overrides`, whose
/// fields its children read, or, for a node with no configuration, its override closure, `<function>__safeDIBuilder`.
/// A configuration of a type built in a `@Sendable` function takes the `Sendable` form, as does each configuration
/// beneath it, so the local can cross into the function.
///
/// A wrapper an actor is sent that is not `@Sendable` (an `Instantiator`, erased or not, or a `LazilyInstantiated` the
/// actor builds) reads its override so too (`isWrapperSentToActor(_:in:)`): its closure is sent with it, so it captures
/// the local, and hands it to the wrapper's function.
///
/// A node on a cycle reads no local: its function takes the places the mock's cycles enter, and is handed its
/// configuration with them (`NodeRecords+MockCycle.swift`). The closure that calls it is `@Sendable` too, so a body that
/// takes no places, whose own overrides that closure could not capture, binds the configuration it hands to the same
/// local before the node's place (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`).
///
/// The node's record is `mockConstruction`'s, marked `@Sendable` as the production kind's is
/// (`NodeRecords+Sendable.swift`); the local is a place of its parent's body, built in place before the node's
/// (`mockOverridesBindingPlace(of:record:in:slots:hasConfigurationByDeclaration:)`).
extension NodeRecords {

	/// Whether a mock root's node captures the local its override is read into: a node built in a `@Sendable` function
	/// where the root's body builds it, and so declares both. A wrapper an actor is sent (`isWrapperSentToActor(_:in:)`)
	/// is built in a function the root's body declares once, before the local, so it is handed the local.
	static func capturesOverridesLocal(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		!isWrapperSentToActor(declaration, in: world) && world.isBuiltByRootAlone(declaration)
	}

	/// The type of the configuration of a node of `instantiable`'s type.
	static func mockConfigurationType(of instantiable: Instantiable) -> TypeDescription {
		.nested(name: ScopeGenerator.mockConfigurationStructName, parentType: instantiable.concreteInstantiable, generics: [])
	}

	/// Whether a node of a mock root's world is built in a `@Sendable` function of its own.
	static func isBuiltInSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		switch world.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
		}
	}

	/// Whether a node of a mock root's world is a wrapper an actor's initializer is sent: an `Instantiator`, erased or
	/// not, or a `LazilyInstantiated`, built by an actor the mock builds with its initializer. The wrapper's closure would
	/// capture the overrides the actor's function was handed, which are not `Sendable`, so its override is read into a
	/// local before it, as a `@Sendable` function's is, and as the walk writes it (`isInsideActorArgument` in
	/// `MockLowering+Walk.swift`).
	static func isWrapperSentToActor(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		switch world.kind(of: declaration) {
		case .instantiator, .erasedInstantiator, .lazy:
			world.isSentToActor(declaration)
		case .constant, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy, .alias, .hole:
			false
		}
	}

	/// Whether a node of a mock root's world, or its root, is an actor the mock builds with its initializer, which is
	/// sent each of its arguments.
	static func isActorBuiltWithInitializer(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		isActorBuiltWithInitializer(world.scope(of: declaration).instantiable, builtBy: world.construction(of: declaration))
	}

	/// Whether a node of `instantiable` built by `construction` is an actor the mock builds with its initializer, as
	/// `isActorBuiltWithInitializer(_:in:)` finds it.
	static func isActorBuiltWithInitializer(_ instantiable: Instantiable, builtBy construction: TypeFactsConstruction) -> Bool {
		instantiable.declarationType == .actorType && !(construction == .handWrittenMock && instantiable.mockInitializer != nil)
	}
}
