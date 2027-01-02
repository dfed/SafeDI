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

/// Which `@Instantiable` declarations say that the type a module means by a name is `Sendable`, for what the actors of one
/// module’s bodies are handed (`TypeBodies.markLevelsSentToActors(forMockGeneration:)`).
///
/// The declarations of a type’s name are read once for each module that hands an actor an instance of the type, however many
/// instances it hands over.
struct SendableDeclarations {
	/// - Parameter makeMentionedDeclarations: Makes what tells which declaration a module means by a type’s name. It is called
	///   at most once, the first time a module mentions a `Sendable` type that another module declares.
	init(makeMentionedDeclarations: @escaping () -> TypeAccessProof.MentionedDeclarations) {
		self.makeMentionedDeclarations = makeMentionedDeclarations
	}

	/// How many times a type was asked about, and how many declarations were read to answer.
	private(set) var steps = 0

	/// Whether `instantiable`, found by the name of `type`, declares that type `Sendable`, and is what `mentioningDeclaration`
	/// means by the name. Another module can declare a type of the same name that the mentioning module can’t name, or that its
	/// own type hides, and that declaration says nothing of the type.
	mutating func contains(_ instantiable: Instantiable, as type: TypeDescription, mentionedBy mentioningDeclaration: Instantiable) -> Bool {
		guard instantiable.concreteInstantiable == type, instantiable.isDeclaredSendable || instantiable.attributesNameMainActor else { return false }
		guard instantiable.moduleName != mentioningDeclaration.moduleName else { return true }
		steps += 1
		let mention = Mention(type: type, declaringModuleName: instantiable.moduleName, mentioningModuleName: mentioningDeclaration.moduleName)
		if let isMeant = isMeantByMention[mention] {
			return isMeant
		} else {
			steps += mentionedDeclarations.numberOfDeclarations(of: type)
			let isMeant = mentionedDeclarations.meaning(of: type, mentionedFrom: .declaration(mentioningDeclaration)).isOnlyDeclaration(inModuleNamed: instantiable.moduleName)
			isMeantByMention[mention] = isMeant
			return isMeant
		}
	}

	/// A type’s name as a module writes it, and the module whose declaration it may mean.
	private struct Mention: Hashable {
		let type: TypeDescription
		let declaringModuleName: String?
		let mentioningModuleName: String?
	}

	private let makeMentionedDeclarations: () -> TypeAccessProof.MentionedDeclarations
	private lazy var mentionedDeclarations = makeMentionedDeclarations()
	private var isMeantByMention = [Mention: Bool]()
}
