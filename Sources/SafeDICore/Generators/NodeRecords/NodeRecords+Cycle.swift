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

	/// Whether `declaration` is built in a `@Sendable` function of its own.
	static func buildsInSendableFunction(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		switch world.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
		}
	}

	/// The labels `declaration`'s body declares: what it instantiates, what it is forwarded and the names it gives aliases.
	static func labelsDeclared(by declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCycleFacts) -> [String] {
		world.scope(of: declaration).instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .instantiated, .forwarded, .aliased:
				dependency.property.label
			case .received:
				nil
			}
		}
	}

	/// What a place's body holds, in the order it builds it: the place of a variant it calls, or a call that closes a cycle
	/// on a variant whose place is being built above it.
	enum BodyEntry: Equatable {
		case place(VariantID)
		/// A call that closes a cycle on `closingOn`'s place, building `building`: the closed-on variant's declaration, or,
		/// in a mock's world, another declaration of its cycle identity (`TwinsOnPath.holdsPlaceOfItsCycleIdentity(_:)`),
		/// whose call hands its own wrapper the function of that place, as today's tree closes a constant and a lazy
		/// declaration of one label and type, or two spellings of one property, on each other.
		case closer(closingOn: VariantID, building: DeclarationID)
	}

}
