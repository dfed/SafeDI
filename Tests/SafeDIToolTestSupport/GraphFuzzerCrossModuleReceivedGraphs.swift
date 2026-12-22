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

// MARK: - Cross-module matrix: Received

extension GraphFuzzerCrossModuleReceived {
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
	@Instantiated#midBuilder#Instantiator<Mid>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<(), AnyA>
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#anyBBuilder#ErasedInstantiator<(), AnyB>
	@Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true)#anyCBuilder#ErasedInstantiator<(), AnyC>
	@Instantiated#pBuilder#Instantiator<P>
	@Received#anyBBuilder#ErasedInstantiator<(), AnyB>
	@Instantiated(onlyIfAvailable: true)#missing#(any MissingP)?
	@Instantiated#leaf#LazilyInstantiated<Leaf>
	@Received#anyCBuilder#ErasedInstantiator<(), AnyC>
	@Instantiated#reader#Reader
	@Received#anyABuilder#ErasedInstantiator<(), AnyA>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: LazilyInstantiated<Leaf>.self)#other#LazilyInstantiated<Leaf>
	@Instantiated#q#Q
	@Received#pBuilder#Instantiator<P>
	@Instantiated#leaf#any LeafP
	@Instantiated#aBuilder#SendableInstantiator<A>
	@Instantiated#bLazy#LazilyInstantiated<B>
	@Received#aBuilder#SendableInstantiator<A>
	@Received#leaf#any LeafP
	@Instantiated#aBuilder#Instantiator<A>
	@Received#aBuilder#Instantiator<A>
	@Received#leaf#LazilyInstantiated<Leaf>
	@Instantiated#bLazy#SendableLazilyInstantiated<B>
	@Forwarded#count#Int
	@Instantiated#bBuilder#Instantiator<B>
	@Instantiated#c#C
	@Received#anyABuilder#SendableErasedInstantiator<(), AnyA>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self, onlyIfAvailable: true)#other#(any LeafP)?
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<(), AnyA>
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#anyBBuilder#SendableErasedInstantiator<(), AnyB>
	@Instantiated#alsoBuilder#Instantiator<A>
	@Instantiated#leaf#Leaf
	@Received#anyBBuilder#SendableErasedInstantiator<(), AnyB>
	@Received(onlyIfAvailable: true)#gone#Leaf?
	@Instantiated#mid#Mid
	@Instantiated#lowBuilder#Instantiator<Low>
	@Instantiated#leaf#SendableLazilyInstantiated<Leaf>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<A.ForwardedProperties, AnyA>
	@Forwarded#name#String
	@Received#leaf#SendableLazilyInstantiated<Leaf>
	@Received#anyABuilder#ErasedInstantiator<A.ForwardedProperties, AnyA>
	@Instantiated#bBuilder#SendableInstantiator<B>
	@Received#bBuilder#SendableInstantiator<B>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: SendableLazilyInstantiated<Leaf>.self)#other#SendableLazilyInstantiated<Leaf>
	@Instantiated#leaf#Instantiator<Leaf>
	@Received(onlyIfAvailable: true)#bBuilder#Instantiator<B>?
	@Received(onlyIfAvailable: true)#cBuilder#Instantiator<C>?
	@Received(onlyIfAvailable: true)#aBuilder#Instantiator<A>?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self)#other#Instantiator<Leaf>
	@Instantiated#cBuilder#Instantiator<C>
	@Instantiated#alsoLazy#LazilyInstantiated<A>
	@Instantiated#b#B
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<Int, AnyA>
	@Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true)#anyCBuilder#SendableErasedInstantiator<(), AnyC>
	@Received#anyCBuilder#SendableErasedInstantiator<(), AnyC>
	@Received#anyABuilder#SendableErasedInstantiator<Int, AnyA>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (SendableLazilyInstantiated<Leaf>).self, onlyIfAvailable: true)#other#SendableLazilyInstantiated<Leaf>?
	@Instantiated#also#A
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self)#other#Leaf
	@Instantiated(onlyIfAvailable: true)#leaf#Leaf?
	@Received#leaf#Leaf?
	@Received(onlyIfAvailable: true)#leaf#Leaf?
	@Received(onlyIfAvailable: true)#anyABuilder#SendableErasedInstantiator<(), AnyA>?
	@Received(onlyIfAvailable: true)#anyBBuilder#SendableErasedInstantiator<(), AnyB>?
	@Received(onlyIfAvailable: true)#aBuilder#SendableInstantiator<A>?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (Instantiator<Leaf>).self, onlyIfAvailable: true)#other#Instantiator<Leaf>?
	@Instantiated#cBuilder#SendableInstantiator<C>
	@Received#bBuilder#Instantiator<B>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self, onlyIfAvailable: true)#other#Leaf?
	@Received#cBuilder#Instantiator<C>
	@Forwarded#onDone#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Received#leaf#Leaf
	@Received(onlyIfAvailable: true)#anyABuilder#SendableErasedInstantiator<@Sendable () -> Void, AnyA>?
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<@Sendable () -> Void, AnyA>
	@Received(onlyIfAvailable: true)#leaf#(any LeafP)?
	@Received#anyABuilder#SendableErasedInstantiator<A.ForwardedProperties, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<A.ForwardedProperties, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<@Sendable () -> Void, AnyA>
	@Received#anyABuilder#ErasedInstantiator<@Sendable () -> Void, AnyA>
	@Received(onlyIfAvailable: true)#bBuilder#SendableInstantiator<B>?
	@Received#cBuilder#SendableInstantiator<C>
	@Received(onlyIfAvailable: true)#anyABuilder#SendableErasedInstantiator<Int, AnyA>?
	@Received(onlyIfAvailable: true)#cBuilder#SendableInstantiator<C>?
	@Received(onlyIfAvailable: true)#anyABuilder#ErasedInstantiator<A.ForwardedProperties, AnyA>?
	@Received#anyABuilder#SendableErasedInstantiator<@Sendable () -> Void, AnyA>
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Leaf>?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self)#other#any LeafP
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<Int, AnyA>
	@Received#leaf#Instantiator<Leaf>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (LazilyInstantiated<Leaf>).self, onlyIfAvailable: true)#other#LazilyInstantiated<Leaf>?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf).self, onlyIfAvailable: true)#other#Leaf?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self)#other#Leaf?
	@Received(onlyIfAvailable: true)#leaf#Instantiator<Leaf>?
	@Received#anyABuilder#ErasedInstantiator<Int, AnyA>
	@Received(onlyIfAvailable: true)#anyABuilder#SendableErasedInstantiator<A.ForwardedProperties, AnyA>?
	@Received(onlyIfAvailable: true)#anyBBuilder#ErasedInstantiator<(), AnyB>?
	@Received(onlyIfAvailable: true)#anyABuilder#ErasedInstantiator<Int, AnyA>?
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Leaf>?
	@Received(onlyIfAvailable: true)#anyABuilder#ErasedInstantiator<(), AnyA>?
	@Received(onlyIfAvailable: true)#anyCBuilder#ErasedInstantiator<(), AnyC>?
	@Received(onlyIfAvailable: true)#anyABuilder#ErasedInstantiator<@Sendable () -> Void, AnyA>?
	@Received(onlyIfAvailable: true)#anyCBuilder#SendableErasedInstantiator<(), AnyC>?
	"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `R~text`, any other declaration as the test matrix wrote it, its line breaks spelled `^`.
	static let declarationTable = """
	M~App~~
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~0
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,4
	C~~A~Instantiable, @unchecked Sendable~public~5,6,7
	C~~B~Instantiable, @unchecked Sendable~public~8,9
	C~~C~Instantiable, @unchecked Sendable~public~10
	C~~Leaf~Instantiable, @unchecked Sendable~public~
	C~~Reader~Instantiable, @unchecked Sendable~public~11
	C~~P~Instantiable, @unchecked Sendable~public~12
	C~~Q~Instantiable, @unchecked Sendable~public~13
	R~public final class AnyA: @unchecked Sendable {^    public init(_ value: A) { self.value = value }^    public let value: A^}
	R~public final class AnyB: @unchecked Sendable {^    public init(_ value: B) { self.value = value }^    public let value: B^}
	R~public final class AnyC: @unchecked Sendable {^    public init(_ value: C) { self.value = value }^    public let value: C^}
	R~public protocol MissingP: Sendable {}
	R~public protocol LeafP: Sendable {}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,15
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~14,16,6,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17
	C~fulfillingAdditionalTypes: [LeafP.self], generateMock: true~Leaf~Instantiable, LeafP, @unchecked Sendable~public~
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~18
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,7,4
	C~~A~Instantiable, @unchecked Sendable~public~20,21
	M~Loops~~
	C~~A~Instantiable, @unchecked Sendable~public~22,23
	C~~B~Instantiable, @unchecked Sendable~public~17
	M~App~Loops~
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24
	C~~B~Instantiable, @unchecked Sendable~public~14,25,9
	C~~C~Instantiable, @unchecked Sendable~public~26
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~Instantiable, LeafP, @unchecked Sendable~public~
	C~~Reader~Instantiable, @unchecked Sendable~public~27
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,29,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,32,17
	C~~B~Instantiable, @unchecked Sendable~public~17,32,9
	C~~Reader~Instantiable, @unchecked Sendable~public~33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~34
	C~~Mid~Instantiable, @unchecked Sendable~public~35
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~36,37
	C~~A~Instantiable, @unchecked Sendable~public~16,6,23,38,39
	C~~B~Instantiable, @unchecked Sendable~public~40
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,36
	C~~A~Instantiable, @unchecked Sendable~public~42,17,43
	C~~B~Instantiable, @unchecked Sendable~public~17,42,6
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~34
	M~Base~~
	C~generateMock: true~Leaf~Instantiable, @unchecked Sendable~public~
	M~Loops~Base~
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,45,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~46
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~47
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~48
	M~App~Base Loops~
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,6
	C~~Mid~Instantiable, @unchecked Sendable~public~19,50
	C~~A~Instantiable, @unchecked Sendable~public~51
	C~~B~Instantiable, @unchecked Sendable~public~36,47,6,9
	C~~Reader~Instantiable, @unchecked Sendable~public~39
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~34
	C~~Low~Instantiable, @unchecked Sendable~public~52,29,53
	C~~A~Instantiable, @unchecked Sendable~public~32,23,9,36
	C~~B~Instantiable, @unchecked Sendable~public~54
	C~~C~Instantiable, @unchecked Sendable~public~55
	C~~Reader~Instantiable, @unchecked Sendable~public~56
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~34,4
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,24
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>?, missing: (any MissingP)?) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.missing = missing^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, missing: (any MissingP)?) {^        self.anyABuilder = anyABuilder^        self.missing = missing^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~0
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~36,28,41,53
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~54,6,56
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~26
	C~generateMock: .public~Leaf~Instantiable, @unchecked Sendable~public~
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,2
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,5
	C~~B~Instantiable, @unchecked Sendable~public~20,33
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,57,6,31
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let reader: Reader^}
	C~~Reader~Instantiable, @unchecked Sendable~public~58
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~0
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~34,4
	C~~Low~Instantiable, @unchecked Sendable~public~59,15,41,30,6
	C~~A~Instantiable, @unchecked Sendable~public~59,42,17
	C~~B~Instantiable, @unchecked Sendable~public~17,42,9
	C~~Reader~Instantiable, @unchecked Sendable~public~60
	C~~Low~Instantiable, @unchecked Sendable~public~7,1,24
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, bBuilder: Instantiator<B>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,59
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~61
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,50,59
	C~~Mid~Instantiable, @unchecked Sendable~public~28,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~0
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~0
	C~~Mid~Instantiable, @unchecked Sendable~public~31,1,2,57
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5,10
	C~~B~Instantiable, @unchecked Sendable~public~10,5,6,33
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~34,4
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~35
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~62
	C~generateMock: .public~P~Instantiable, @unchecked Sendable~public~12
	C~generateMock: .public~Q~Instantiable, @unchecked Sendable~public~13
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~34
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~15,29,30,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~63,59
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~64,9
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~61
	C~generateMock: true~P~Instantiable, @unchecked Sendable~public~12
	C~generateMock: true~Q~Instantiable, @unchecked Sendable~public~13
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,29,36,4
	C~~A~Instantiable, @unchecked Sendable~public~32,23,36
	C~~B~Instantiable, @unchecked Sendable~public~17,33
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,30
	C~~A~Instantiable, @unchecked Sendable~public~32
	C~~B~Instantiable, @unchecked Sendable~public~54,9,44
	C~~Reader~Instantiable, @unchecked Sendable~public~65
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~34
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,50,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: SendableInstantiator<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, cBuilder: SendableInstantiator<C>, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let cBuilder: SendableInstantiator<C>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~34
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,20
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~36,20,67,6,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~56
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~15,29,50
	C~~A~Instantiable, @unchecked Sendable~public~31,32,6
	C~~B~Instantiable, @unchecked Sendable~public~17,9
	C~~Reader~Instantiable, @unchecked Sendable~public~61
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, other: (any LeafP)?) {^        self.anyABuilder = anyABuilder^        self.other = other^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self, onlyIfAvailable: true) public let other: (any LeafP)?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,50,6,14
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~68
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19,24
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, count: Int, leaf: Leaf?) {^        self.bBuilder = bBuilder^        self.count = count^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Forwarded public let count: Int^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~0,4
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,49
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,67
	C~~B~Instantiable, @unchecked Sendable~public~69,27
	C~~C~Instantiable, @unchecked Sendable~public~20
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,6,70,31
	C~~B~Instantiable, @unchecked Sendable~public~25,71
	C~~C~Instantiable, @unchecked Sendable~public~72
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73,31
	C~~Low~Instantiable, @unchecked Sendable~public~36,1,24,30
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>?) {^        self.bBuilder = bBuilder^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?, missing: (any MissingP)?, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.missing = missing^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,57
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>?, aBuilder: Instantiator<A>?) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, aBuilder: Instantiator<A>?, bBuilder: Instantiator<B>?, reader: Reader) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,57,36
	C~~A~Instantiable, @unchecked Sendable~public~22,9
	C~~B~Instantiable, @unchecked Sendable~public~25
	C~~A~Instantiable, @unchecked Sendable~public~22,23,38,74
	C~~B~Instantiable, @unchecked Sendable~public~75
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~76,14
	C~~Mid~Instantiable, @unchecked Sendable~public~7,77,24,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,70
	C~~B~Instantiable, @unchecked Sendable~public~78,33
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,50
	C~~A~Instantiable, @unchecked Sendable~public~5,10,6,9,7
	C~~B~Instantiable, @unchecked Sendable~public~10,5
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,57
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~79
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~64,9,14
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~27
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, missing: (any MissingP)?) {^        self.b = b^        self.missing = missing^    }^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, c: C, reader: Reader) {^        self.leaf = leaf^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,50
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,15,29
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,32,23,38,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,57,6
	C~~A~Instantiable, @unchecked Sendable~public~16
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,50,6,31
	C~~A~Instantiable, @unchecked Sendable~public~32,26,9
	C~~B~Instantiable, @unchecked Sendable~public~26,32
	C~~A~Instantiable, @unchecked Sendable~public~16,9,7
	C~~B~Instantiable, @unchecked Sendable~public~10
	C~~Reader~Instantiable, @unchecked Sendable~public~21
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,57,4
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,29,66,6,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~14,32,23
	C~~B~Instantiable, @unchecked Sendable~public~80,9
	C~~C~Instantiable, @unchecked Sendable~public~17
	C~~Reader~Instantiable, @unchecked Sendable~public~18
	C~~Low~Instantiable, @unchecked Sendable~public~52,41
	C~~A~Instantiable, @unchecked Sendable~public~14,79,23,9
	C~~B~Instantiable, @unchecked Sendable~public~81
	C~~Reader~Instantiable, @unchecked Sendable~public~74
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,29,66,4
	C~~A~Instantiable, @unchecked Sendable~public~63,23
	C~~B~Instantiable, @unchecked Sendable~public~31,82,9
	C~~C~Instantiable, @unchecked Sendable~public~64
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16
	C~~B~Instantiable, @unchecked Sendable~public~17,9,36
	C~~Reader~Instantiable, @unchecked Sendable~public~43
	C~~Mid~Instantiable, @unchecked Sendable~public~19,2,49,7
	C~~A~Instantiable, @unchecked Sendable~public~5,9
	C~~B~Instantiable, @unchecked Sendable~public~69
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~34,4
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~37,2,3
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,23,38
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8,6,9,36
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~40
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~43
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~35
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,30,7,4
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~22
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,6,33
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~76,36
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~41,23,38,36
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~75,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~43
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~0,4
	C~~Low~Instantiable, @unchecked Sendable~public~15,57,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~7,41,6,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,23,9
	C~~B~Instantiable, @unchecked Sendable~public~25,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~52,44
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,9,7
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~11
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,29,57,14
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, gone: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.gone = gone^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~37,59
	C~~A~Instantiable, @unchecked Sendable~public~16,23,38,59
	C~~B~Instantiable, @unchecked Sendable~public~83,60
	C~~Mid~Instantiable, @unchecked Sendable~public~44,73,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,84,70,9
	C~~A~Instantiable, @unchecked Sendable~public~67
	C~~B~Instantiable, @unchecked Sendable~public~69,9,7
	C~~Reader~Instantiable, @unchecked Sendable~public~85
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,50
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19,31
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, missing: (any MissingP)?, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.missing = missing^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let leaf: Leaf^}
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~71
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~45,47,23,38
	C~~B~Instantiable, @unchecked Sendable~public~14,47,45,9
	C~~Reader~Instantiable, @unchecked Sendable~public~86
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,50
	C~~A~Instantiable, @unchecked Sendable~public~16,7
	C~~B~Instantiable, @unchecked Sendable~public~25,6,33
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~15
	C~~A~Instantiable, @unchecked Sendable~public~41,6,23,38
	C~~Mid~Instantiable, @unchecked Sendable~public~1,24,3,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,14
	C~~B~Instantiable, @unchecked Sendable~public~8,33
	C~~Mid~Instantiable, @unchecked Sendable~public~19
	C~~A~Instantiable, @unchecked Sendable~public~51,6,23
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28,29,50
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, other: SendableLazilyInstantiated<Leaf>?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.other = other^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (SendableLazilyInstantiated<Leaf>).self, onlyIfAvailable: true) public let other: SendableLazilyInstantiated<Leaf>?^}
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: SendableLazilyInstantiated<B>) {^        self.bLazy = bLazy^    }^^    @Instantiated public let bLazy: SendableLazilyInstantiated<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, reader: Reader) {^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,59
	C~~Mid~Instantiable, @unchecked Sendable~public~1,24,3,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67
	C~~B~Instantiable, @unchecked Sendable~public~8,6
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5
	C~~B~Instantiable, @unchecked Sendable~public~10,9,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73,36
	C~~A~Instantiable, @unchecked Sendable~public~41,70
	C~~B~Instantiable, @unchecked Sendable~public~84,6,39
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~19,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23,38,9
	C~~B~Instantiable, @unchecked Sendable~public~20,6
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, reader: Reader, leaf: Leaf?) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C) {^        self.c = c^    }^^    @Instantiated public let c: C^}
	R~@Instantiable(generateMock: true)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~33
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,50
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~87
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, bBuilder: Instantiator<B>, count: Int) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.count = count^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Forwarded public let count: Int^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~48
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~34,4
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~15,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~64,70,9,14
	C~fulfillingAdditionalTypes: [LeafP.self], generateMock: .public~Leaf~Instantiable, LeafP, @unchecked Sendable~public~
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~74
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~44,15,30
	C~~A~Instantiable, @unchecked Sendable~public~44,22,6,9
	C~~Reader~Instantiable, @unchecked Sendable~public~88
	C~~Mid~Instantiable, @unchecked Sendable~public~36,52
	C~~A~Instantiable, @unchecked Sendable~public~16,23,56
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,66,57,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~79
	C~~B~Instantiable, @unchecked Sendable~public~82
	C~~Mid~Instantiable, @unchecked Sendable~public~1,57
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~24
	C~~B~Instantiable, @unchecked Sendable~public~69,9,14
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~36,15,41,4
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, count: Int, name: String, reader: Reader) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.count = count^        self.name = name^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received public let bBuilder: SendableInstantiator<B>^}
	C~~Low~Instantiable, @unchecked Sendable~public~59,15,50,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, missing: (any MissingP)?, other: Leaf?) {^        self.b = b^        self.missing = missing^        self.other = other^    }^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self) public let other: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~~Low~Instantiable, @unchecked Sendable~public~19,2,49,4
	C~~Reader~Instantiable, @unchecked Sendable~public~89
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,29,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,6
	C~~B~Instantiable, @unchecked Sendable~public~26
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~15
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,6,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~59,25,9
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~64
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~68
	C~~Mid~Instantiable, @unchecked Sendable~public~1,57,4
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~16
	C~~B~Instantiable, @unchecked Sendable~public~10,9,59
	C~~Reader~Instantiable, @unchecked Sendable~public~68
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,49
	C~~A~Instantiable, @unchecked Sendable~public~31,67,9
	C~~Reader~Instantiable, @unchecked Sendable~public~90
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,17,70,9,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,7
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~14,15,41,66,57
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, missing: (any MissingP)?) {^        self.bBuilder = bBuilder^        self.missing = missing^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>, gone: Leaf?) {^        self.cBuilder = cBuilder^        self.gone = gone^    }^^    @Received public let cBuilder: SendableInstantiator<C>^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	R~@Instantiable(generateMock: true)^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~0
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,31
	C~~B~Instantiable, @unchecked Sendable~public~20,9
	C~~Reader~Instantiable, @unchecked Sendable~public~71
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,50,31,4
	C~~Mid~Instantiable, @unchecked Sendable~public~19,2,49
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>?, reader: Reader, leaf: Leaf) {^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>?) {^        self.cBuilder = cBuilder^    }^^    @Received(onlyIfAvailable: true) public let cBuilder: Instantiator<C>?^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?) {^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^}
	C~~A~Instantiable, @unchecked Sendable~public~51,23,38
	C~~B~Instantiable, @unchecked Sendable~public~7,25,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,6
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,50
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>) {^        self.bLazy = bLazy^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^}
	R~@Instantiable(generateMock: true)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~31,28,29,30
	C~~B~Instantiable, @unchecked Sendable~public~26,6,71
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17,23,38
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42,33
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,15,41,4
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,57,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~14,79,64,6
	C~~B~Instantiable, @unchecked Sendable~public~64,79,74
	C~~Reader~Instantiable, @unchecked Sendable~public~91
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,30,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~59,24
	C~~B~Instantiable, @unchecked Sendable~public~10,9
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: any LeafP) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, leaf: any LeafP) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let leaf: any LeafP^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,57,6,14
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,53,6
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^    }^^    @Received public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	R~@Instantiable(generateMock: .public)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~0,4
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~15,57,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24,44
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,6,9
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~92
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~15,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,23,9,14
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,50,6,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~41,9,36
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~39
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~14,15,6
	C~~A~Instantiable, @unchecked Sendable~public~14,41
	C~~Low~Instantiable, @unchecked Sendable~public~19,6
	C~~A~Instantiable, @unchecked Sendable~public~24,23,38
	C~~B~Instantiable, @unchecked Sendable~public~25,9,36
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,3
	C~~A~Instantiable, @unchecked Sendable~public~5,6
	C~~B~Instantiable, @unchecked Sendable~public~59,8,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, reader: Reader, leaf: Leaf) {^        self.bLazy = bLazy^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C) {^        self.c = c^    }^^    @Instantiated public let c: C^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,57,31
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~14,1,24,57
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, bBuilder: Instantiator<B>, reader: Reader) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: any LeafP^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~92
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,30,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5
	C~~B~Instantiable, @unchecked Sendable~public~10,6,9,44
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,87,24,4
	C~~A~Instantiable, @unchecked Sendable~public~67,93,23,9
	C~~B~Instantiable, @unchecked Sendable~public~93,67,6
	C~~Mid~Instantiable, @unchecked Sendable~public~19,57,44
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~20,9,44
	C~~Mid~Instantiable, @unchecked Sendable~public~1,30
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, missing: (any MissingP)?) {^        self.anyABuilder = anyABuilder^        self.missing = missing^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~52,41
	C~~A~Instantiable, @unchecked Sendable~public~79,23
	C~~A~Instantiable, @unchecked Sendable~public~22,9,14
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,50,6
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~34,4
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,6,70
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~17
	C~~Mid~Instantiable, @unchecked Sendable~public~15,7
	C~~A~Instantiable, @unchecked Sendable~public~24,23,38,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,28,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,41,9
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~26
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~74
	C~~Mid~Instantiable, @unchecked Sendable~public~28,30,59,4
	C~~A~Instantiable, @unchecked Sendable~public~22,9,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,57,44
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,6,44
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>?, anyABuilder: ErasedInstantiator<(), AnyA>?, missing: (any MissingP)?) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.missing = missing^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, anyABuilder: ErasedInstantiator<(), AnyA>?, anyBBuilder: ErasedInstantiator<(), AnyB>?, reader: Reader) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Leaf^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,50,4
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~73,29
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,84,6,70
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~84,32
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~0,4
	C~~Mid~Instantiable, @unchecked Sendable~public~15,31
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, count: Int, leaf: Leaf?) {^        self.b = b^        self.count = count^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Forwarded public let count: Int^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, missing: (any MissingP)?) {^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~76
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~41,23,38
	C~~C~Instantiable, @unchecked Sendable~public~94
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~17,33
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,57,6,59
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~59,19,24,49
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>?, count: Int) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.count = count^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^^    @Forwarded public let count: Int^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>?, leaf: Leaf?) {^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let cBuilder: Instantiator<C>?^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable(generateMock: .public)^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?) {^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~31,28,30,6,4
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,61
	C~~Mid~Instantiable, @unchecked Sendable~public~19,2,50,4
	C~~A~Instantiable, @unchecked Sendable~public~5,36
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~87
	C~~A~Instantiable, @unchecked Sendable~public~24,23
	C~~C~Instantiable, @unchecked Sendable~public~93
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~77,2,14
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>?, missing: (any MissingP)?, onDone: @escaping @Sendable () -> Void, leaf: any LeafP) {^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.onDone = onDone^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Forwarded public let onDone: @Sendable () -> Void^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Void, AnyA>?, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Void, AnyA>?^^    @Instantiated public let reader: Reader^}
	C~~Low~Instantiable, @unchecked Sendable~public~31,15,41,57
	C~~A~Instantiable, @unchecked Sendable~public~31,42
	C~~B~Instantiable, @unchecked Sendable~public~17,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~15,29,66
	C~~A~Instantiable, @unchecked Sendable~public~63,70,9,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,73
	C~~A~Instantiable, @unchecked Sendable~public~7,16,70
	C~~B~Instantiable, @unchecked Sendable~public~25,85
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,6,4
	C~~A~Instantiable, @unchecked Sendable~public~64,23,38
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,30
	C~~A~Instantiable, @unchecked Sendable~public~41
	C~~B~Instantiable, @unchecked Sendable~public~62,6
	C~~Mid~Instantiable, @unchecked Sendable~public~87,2,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~36,95,96,23
	C~~B~Instantiable, @unchecked Sendable~public~96,95,56
	C~~Low~Instantiable, @unchecked Sendable~public~15,50
	C~~A~Instantiable, @unchecked Sendable~public~59,22
	C~~B~Instantiable, @unchecked Sendable~public~25,60
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,2,49
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5,23,38,36
	C~~B~Instantiable, @unchecked Sendable~public~69,97
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~73,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~59,41,70,9
	C~~C~Instantiable, @unchecked Sendable~public~84
	C~~Mid~Instantiable, @unchecked Sendable~public~28,6
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>?, reader: Reader, leaf: any LeafP) {^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>?^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: any LeafP^}
	C~~Low~Instantiable, @unchecked Sendable~public~87,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23,31
	C~~B~Instantiable, @unchecked Sendable~public~96,9
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~28,29,30,6,14
	C~~Low~Instantiable, @unchecked Sendable~public~31,28,41
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42
	C~~B~Instantiable, @unchecked Sendable~public~26,9
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~97
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,57,36
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~17,6,9,36
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~77,2,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,78,70
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~78,5
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,57,6,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~26,9,7
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~21
	C~~Low~Instantiable, @unchecked Sendable~public~15,50,6,36
	C~~B~Instantiable, @unchecked Sendable~public~25,43
	C~~Mid~Instantiable, @unchecked Sendable~public~76,41,53,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,23,38,90
	C~~C~Instantiable, @unchecked Sendable~public~75
	C~~Mid~Instantiable, @unchecked Sendable~public~28,41,53,57,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,59
	C~~B~Instantiable, @unchecked Sendable~public~54,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,30,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,92
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~33
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,6
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~62,9,44
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,17
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17,42,6,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,50,31
	C~~Low~Instantiable, @unchecked Sendable~public~73,29
	C~~A~Instantiable, @unchecked Sendable~public~36,32,6,70
	C~~B~Instantiable, @unchecked Sendable~public~84,9
	C~~Reader~Instantiable, @unchecked Sendable~public~97
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~59,19,24,49
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,70
	C~~B~Instantiable, @unchecked Sendable~public~69,9
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,57
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~63,62,6
	C~~B~Instantiable, @unchecked Sendable~public~7,62,63,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~31,15,41,4
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,6,9
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~58
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,76,29
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,75,23,38,68
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~75,32
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~89
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,1,30
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~7,32,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,28,29,53,30
	C~~Mid~Instantiable, @unchecked Sendable~public~37,2,44,4
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, count: Int, name: String, other: Instantiator<Leaf>) {^        self.anyBBuilder = anyBBuilder^        self.count = count^        self.name = name^        self.other = other^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self) public let other: Instantiator<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<A.ForwardedProperties, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<A.ForwardedProperties, AnyA>^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~37,24
	C~~A~Instantiable, @unchecked Sendable~public~67,40,23,38
	C~~B~Instantiable, @unchecked Sendable~public~44,40,67,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,6,9,7
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~10
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,6,9,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,30,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,23
	C~~B~Instantiable, @unchecked Sendable~public~69,6,9,7
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,30
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~79,6
	C~~B~Instantiable, @unchecked Sendable~public~64
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,57,6,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~41
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~91
	C~~Mid~Instantiable, @unchecked Sendable~public~73,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,6,70,33
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,23,9,59
	C~~Low~Instantiable, @unchecked Sendable~public~15
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,24,70
	C~~B~Instantiable, @unchecked Sendable~public~25,6,89
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,9,7
	C~~B~Instantiable, @unchecked Sendable~public~20
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,2,3,30,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~14,8,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~18
	C~~Mid~Instantiable, @unchecked Sendable~public~59,15,30,6
	C~~B~Instantiable, @unchecked Sendable~public~25,91
	C~~Mid~Instantiable, @unchecked Sendable~public~15,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,23,38,44
	C~~B~Instantiable, @unchecked Sendable~public~25,9
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,57,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,24,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~90
	C~~Low~Instantiable, @unchecked Sendable~public~7,19,24,49
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,67
	C~~Low~Instantiable, @unchecked Sendable~public~1,30
	C~~A~Instantiable, @unchecked Sendable~public~98,9,59
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~14,1,2,3
	C~~A~Instantiable, @unchecked Sendable~public~14,5
	C~~Low~Instantiable, @unchecked Sendable~public~14,73
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~16,70
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,24,57,14
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,10,6,9,14
	C~~B~Instantiable, @unchecked Sendable~public~10,67
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17,6
	C~~B~Instantiable, @unchecked Sendable~public~17,42,9,36
	C~~A~Instantiable, @unchecked Sendable~public~31,41,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,15,50
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,29,6
	C~~A~Instantiable, @unchecked Sendable~public~32,70,9,36
	C~~A~Instantiable, @unchecked Sendable~public~59,24
	C~~B~Instantiable, @unchecked Sendable~public~25,68
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,15,30
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~76,6
	C~~A~Instantiable, @unchecked Sendable~public~41,23,38
	C~~B~Instantiable, @unchecked Sendable~public~94,9,7
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~44,37,2,3
	C~~A~Instantiable, @unchecked Sendable~public~44,95,23,38
	C~~B~Instantiable, @unchecked Sendable~public~99,9
	C~~C~Instantiable, @unchecked Sendable~public~83
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~14,25,6,9
	C~~A~Instantiable, @unchecked Sendable~public~7,67,23
	C~~B~Instantiable, @unchecked Sendable~public~20,11
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~7,19,24
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,30,6,31
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~71
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~15,7
	C~~A~Instantiable, @unchecked Sendable~public~24,6,70,7
	C~~B~Instantiable, @unchecked Sendable~public~17,89
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~73
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,70,31
	C~~B~Instantiable, @unchecked Sendable~public~25,33
	C~~Low~Instantiable, @unchecked Sendable~public~77,6,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~78,70,9,36
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,31
	C~~A~Instantiable, @unchecked Sendable~public~45,47,70,9,31
	C~~B~Instantiable, @unchecked Sendable~public~47,45,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,95
	C~~C~Instantiable, @unchecked Sendable~public~98
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,30,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,57
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, bBuilder: SendableInstantiator<B>, reader: Reader) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~14,28,57
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, other: any LeafP) {^        self.bBuilder = bBuilder^        self.other = other^    }^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self) public let other: any LeafP^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,2,44
	C~~A~Instantiable, @unchecked Sendable~public~5,20,44
	C~~B~Instantiable, @unchecked Sendable~public~20,5,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,70
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,50,4
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, reader: Reader, leaf: SendableLazilyInstantiated<Leaf>) {^        self.aBuilder = aBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~77
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51,70,9,36
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,6
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~100
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, count: Int) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.count = count^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let aBuilder: Instantiator<A>^^    @Forwarded public let count: Int^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, reader: Reader, leaf: SendableLazilyInstantiated<Leaf>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~15
	C~~B~Instantiable, @unchecked Sendable~public~17,9,31
	C~~Mid~Instantiable, @unchecked Sendable~public~28,57
	C~~A~Instantiable, @unchecked Sendable~public~36,41
	C~~B~Instantiable, @unchecked Sendable~public~26,43
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~37,6
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, count: Int, name: String, leaf: any LeafP) {^        self.b = b^        self.count = count^        self.name = name^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<A.ForwardedProperties, AnyA>, leaf: (any LeafP)?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Received public let anyABuilder: ErasedInstantiator<A.ForwardedProperties, AnyA>^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~73
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, onDone: @escaping @Sendable () -> Void) {^        self.bBuilder = bBuilder^        self.onDone = onDone^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, c: C, reader: Reader) {^        self.leaf = leaf^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<@Sendable () -> Void, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Void, AnyA>^}
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~15,41,57,31,4
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, reader: Reader) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~7,51,6,23,9
	C~~B~Instantiable, @unchecked Sendable~public~93
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~87
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, bBuilder: Instantiator<B>, count: Int, name: String) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.count = count^        self.name = name^    }^^    @Instantiated public let leaf: Leaf^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, reader: Reader) {^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: true)^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,4
	C~~Mid~Instantiable, @unchecked Sendable~public~1,50,36
	C~~A~Instantiable, @unchecked Sendable~public~98,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, missing: (any MissingP)?, count: Int, name: String, other: (any LeafP)?) {^        self.aBuilder = aBuilder^        self.missing = missing^        self.count = count^        self.name = name^        self.other = other^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self, onlyIfAvailable: true) public let other: (any LeafP)?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,19
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~91
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,15
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,23
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,6,9
	C~~A~Instantiable, @unchecked Sendable~public~24,33
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~44,28,50
	C~~Low~Instantiable, @unchecked Sendable~public~31,15,41,50
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, missing: (any MissingP)?, reader: Reader) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~45
	C~~B~Instantiable, @unchecked Sendable~public~46,61
	C~~C~Instantiable, @unchecked Sendable~public~47
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,50,59
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~95,98
	C~~B~Instantiable, @unchecked Sendable~public~98,95,6
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,30,7
	C~~A~Instantiable, @unchecked Sendable~public~42,17,6,9
	C~~B~Instantiable, @unchecked Sendable~public~17,42
	C~~Mid~Instantiable, @unchecked Sendable~public~52,29
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<Int, AnyA>, count: Int, leaf: any LeafP) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.count = count^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<Int, AnyA>^^    @Forwarded public let count: Int^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<Int, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, missing: (any MissingP)?, leaf: (any LeafP)?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.leaf = leaf^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<Int, AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~44,19,50,4
	C~~A~Instantiable, @unchecked Sendable~public~24,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,19,2,57,6,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,5
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~20,9
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~19,44,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,6,70
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~47,9
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~65
	C~~Low~Instantiable, @unchecked Sendable~public~19,57,44
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~16,92
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, missing: (any MissingP)?, count: Int, name: String) {^        self.bBuilder = bBuilder^        self.missing = missing^        self.count = count^        self.name = name^    }^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,70
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,9,14
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,6,59
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,61
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,23,14
	C~~Low~Instantiable, @unchecked Sendable~public~7,28,50,4
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,51
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,29,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, aBuilder: SendableInstantiator<A>, reader: Reader) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~44,19,4
	C~~A~Instantiable, @unchecked Sendable~public~24,6,70,88
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~87,44,4
	C~~A~Instantiable, @unchecked Sendable~public~96,23,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~15,29
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~63,23,38,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~64,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~27
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,49,50,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,6,68
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,24,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, reader: Reader) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received public let bBuilder: Instantiator<B>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~52,41
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,55,23
	C~~B~Instantiable, @unchecked Sendable~public~44,55,42,9
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~59,1,2,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,10
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,5,91
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Leaf^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,30
	C~~Mid~Instantiable, @unchecked Sendable~public~44,1,57,6
	C~~A~Instantiable, @unchecked Sendable~public~10,33
	C~~Mid~Instantiable, @unchecked Sendable~public~59,28,29
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~63,91
	C~~B~Instantiable, @unchecked Sendable~public~62
	C~~Mid~Instantiable, @unchecked Sendable~public~19,59,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, onDone: @escaping @Sendable () -> Void) {^        self.bLazy = bLazy^        self.onDone = onDone^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?, leaf: Leaf?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^^    @Received public let leaf: Leaf?^}
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~19,24,50,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~47
	C~~A~Instantiable, @unchecked Sendable~public~47,70
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~1,2,50,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,10
	C~~B~Instantiable, @unchecked Sendable~public~10,5,6
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,24,50,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~47,6
	C~~B~Instantiable, @unchecked Sendable~public~94,9,59
	C~~Mid~Instantiable, @unchecked Sendable~public~77,2,3,6,44,4
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, onDone: @escaping @Sendable () -> Void, leaf: Instantiator<Leaf>) {^        self.anyBBuilder = anyBBuilder^        self.onDone = onDone^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Forwarded public let onDone: @Sendable () -> Void^^    @Received public let leaf: Instantiator<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^    }^^    @Received public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Void, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<@Sendable () -> Void, AnyA>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~15,36
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?) {^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^}
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,53
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, missing: (any MissingP)?, gone: Leaf?) {^        self.anyCBuilder = anyCBuilder^        self.missing = missing^        self.gone = gone^    }^^    @Received public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~~A~Instantiable, @unchecked Sendable~public~20,23,38,9,31
	C~~Mid~Instantiable, @unchecked Sendable~public~28,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, bLazy: SendableLazilyInstantiated<B>, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.bLazy = bLazy^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^^    @Instantiated public let bLazy: SendableLazilyInstantiated<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>?^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, reader: Reader, leaf: SendableLazilyInstantiated<Leaf>) {^        self.bLazy = bLazy^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, missing: (any MissingP)?) {^        self.c = c^        self.missing = missing^    }^^    @Instantiated public let c: C^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,57
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,31,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,70,31
	C~~B~Instantiable, @unchecked Sendable~public~64,58
	C~~Mid~Instantiable, @unchecked Sendable~public~36,19,24,49
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~36,67,70
	C~~B~Instantiable, @unchecked Sendable~public~69,43
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~36,16,23,38,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~44,73,29,4
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, onDone: @escaping @Sendable () -> Void, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.onDone = onDone^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Forwarded public let onDone: @Sendable () -> Void^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<@Sendable () -> Void, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Void, AnyA>^}
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~65
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~31,15,29,66,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,32
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~80,6,9
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~58
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~1,2,57,6
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~41,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~95,7
	C~~B~Instantiable, @unchecked Sendable~public~98,21
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,57,4
	C~~A~Instantiable, @unchecked Sendable~public~79,31
	C~~B~Instantiable, @unchecked Sendable~public~64,33
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,4
	C~~A~Instantiable, @unchecked Sendable~public~44,32
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,57
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, reader: Reader, leaf: Instantiator<Leaf>) {^        self.c = c^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~44,1,2
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,50
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,15
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23
	C~~B~Instantiable, @unchecked Sendable~public~25,61
	C~~A~Instantiable, @unchecked Sendable~public~17,6,9,14
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,30
	C~~A~Instantiable, @unchecked Sendable~public~5,10,9,44
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,50,36
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, reader: Reader) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: B^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, missing: (any MissingP)?) {^        self.anyABuilder = anyABuilder^        self.missing = missing^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~36,76
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~36,51,23,38
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,59
	C~~A~Instantiable, @unchecked Sendable~public~51,6,9,59
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,6,7,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, reader: Reader, leaf: LazilyInstantiated<Leaf>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~7,51
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,52,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~59,51,23
	C~~B~Instantiable, @unchecked Sendable~public~55,61
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,24,57,6
	C~~B~Instantiable, @unchecked Sendable~public~20,9,14
	C~~Low~Instantiable, @unchecked Sendable~public~1,30,7,4
	C~~A~Instantiable, @unchecked Sendable~public~51,9,7
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,50
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,53,6,31
	C~~A~Instantiable, @unchecked Sendable~public~32,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~87,2,4
	C~~A~Instantiable, @unchecked Sendable~public~95,23,9,59
	C~~B~Instantiable, @unchecked Sendable~public~96
	C~~Mid~Instantiable, @unchecked Sendable~public~15,57
	C~~A~Instantiable, @unchecked Sendable~public~64
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, missing: (any MissingP)?) {^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,9,14
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,15,41,66
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, onDone: @escaping @Sendable () -> Void, other: Leaf?) {^        self.bBuilder = bBuilder^        self.onDone = onDone^        self.other = other^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf).self, onlyIfAvailable: true) public let other: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>) {^        self.cBuilder = cBuilder^    }^^    @Received public let cBuilder: SendableInstantiator<C>^}
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,66,57,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42
	C~~B~Instantiable, @unchecked Sendable~public~80
	C~~Low~Instantiable, @unchecked Sendable~public~1,2
	C~~A~Instantiable, @unchecked Sendable~public~5,10
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,76,29
	C~~A~Instantiable, @unchecked Sendable~public~32,75,23,38
	C~~B~Instantiable, @unchecked Sendable~public~75,32,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,2,3,59
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~5
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~8,9
	C~~A~Instantiable, @unchecked Sendable~public~67,20,6,14
	C~~B~Instantiable, @unchecked Sendable~public~20,67,33
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,33
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~47
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,59,4
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,9,59
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~26
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,66
	C~~A~Instantiable, @unchecked Sendable~public~42
	C~~B~Instantiable, @unchecked Sendable~public~36,80,9
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~52,29,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,23,14
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~55,9
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~1,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,30
	C~~A~Instantiable, @unchecked Sendable~public~36,98,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,50,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,31
	C~~B~Instantiable, @unchecked Sendable~public~25,6,9
	C~~Mid~Instantiable, @unchecked Sendable~public~36,1,2,3
	C~~A~Instantiable, @unchecked Sendable~public~5
	C~~Mid~Instantiable, @unchecked Sendable~public~15,29,66
	C~~A~Instantiable, @unchecked Sendable~public~14,32
	C~~B~Instantiable, @unchecked Sendable~public~80,33
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24
	C~~A~Instantiable, @unchecked Sendable~public~67,20
	C~~B~Instantiable, @unchecked Sendable~public~20,67
	C~~Mid~Instantiable, @unchecked Sendable~public~19,57,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, reader: Reader) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: B^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49
	C~~A~Instantiable, @unchecked Sendable~public~45,70
	C~~B~Instantiable, @unchecked Sendable~public~46
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~76
	C~~A~Instantiable, @unchecked Sendable~public~44,51,23,38
	C~~B~Instantiable, @unchecked Sendable~public~25,6,92
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~52
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~24,23
	C~~B~Instantiable, @unchecked Sendable~public~55,9,36
	C~~Mid~Instantiable, @unchecked Sendable~public~1,4
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,36
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~26,9,36
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~14,1,2,3,50,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,5
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~8,33
	C~~Mid~Instantiable, @unchecked Sendable~public~1,36,4
	C~~A~Instantiable, @unchecked Sendable~public~24,6,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,28,29,6
	C~~A~Instantiable, @unchecked Sendable~public~63,62,9
	C~~B~Instantiable, @unchecked Sendable~public~62,63
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,6,31
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>?, anyABuilder: ErasedInstantiator<(), AnyA>?, other: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.other = other^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf).self, onlyIfAvailable: true) public let other: Leaf?^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?, anyBBuilder: ErasedInstantiator<(), AnyB>?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1
	C~~A~Instantiable, @unchecked Sendable~public~98,9,44
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17,70
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,14
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~26,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,30
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,53,57
	C~~A~Instantiable, @unchecked Sendable~public~67,20,36
	C~~B~Instantiable, @unchecked Sendable~public~20,67,9
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,5,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, anyBBuilder: SendableErasedInstantiator<(), AnyB>?) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received(onlyIfAvailable: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>?, leaf: Leaf?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>?^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~~A~Instantiable, @unchecked Sendable~public~45,33
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~44,19,24,49,50
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19
	C~~A~Instantiable, @unchecked Sendable~public~59,20,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,59
	C~~A~Instantiable, @unchecked Sendable~public~42,59
	C~~B~Instantiable, @unchecked Sendable~public~80,91
	C~~Mid~Instantiable, @unchecked Sendable~public~14,15,41,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,42,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~59,51,9
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~10
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,6
	C~~B~Instantiable, @unchecked Sendable~public~8
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: LazilyInstantiated<Leaf>) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,9,14
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~36,28,29,53,6
	C~~A~Instantiable, @unchecked Sendable~public~36,32,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,9,14
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~89
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,9,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Instantiated public let b: B^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: Instantiator<Leaf>) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self) public let other: Instantiator<Leaf>^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,2,49,6
	C~~A~Instantiable, @unchecked Sendable~public~7,5,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~0,4
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,53,50,14
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,57
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,26,9,14
	C~~Mid~Instantiable, @unchecked Sendable~public~19,36
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~16
	C~~B~Instantiable, @unchecked Sendable~public~20,97
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~95,98,14
	C~~B~Instantiable, @unchecked Sendable~public~98,95,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,7
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,47,23,33
	C~~B~Instantiable, @unchecked Sendable~public~47,45
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,53
	C~~B~Instantiable, @unchecked Sendable~public~36,54,6,9
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~7,77
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~7,51,70
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,89
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~78
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,59
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,68
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,57,6,31
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~79,71
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~82
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~64
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,50
	C~~B~Instantiable, @unchecked Sendable~public~20,67,9,44
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,44
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: Instantiator<Leaf>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, missing: (any MissingP)?, other: Instantiator<Leaf>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.missing = missing^        self.other = other^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self) public let other: Instantiator<Leaf>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,4
	C~~A~Instantiable, @unchecked Sendable~public~79
	C~~Mid~Instantiable, @unchecked Sendable~public~19,6
	C~~A~Instantiable, @unchecked Sendable~public~20
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~28,50
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~44,1
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~15,31
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B) {^        self.b = b^    }^^    @Instantiated public let b: B^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, leaf: Leaf) {^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let c: C^^    @Received public let leaf: Leaf^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,57
	C~~A~Instantiable, @unchecked Sendable~public~51,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,29,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~63,6,31
	C~~B~Instantiable, @unchecked Sendable~public~64,61
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~44,87,2
	C~~A~Instantiable, @unchecked Sendable~public~44,5,93,23,9
	C~~B~Instantiable, @unchecked Sendable~public~93,5
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,30,44
	C~~B~Instantiable, @unchecked Sendable~public~10,88
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,57,6,4
	C~~A~Instantiable, @unchecked Sendable~public~42,36
	C~~Low~Instantiable, @unchecked Sendable~public~1,2,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~59,5
	C~~Low~Instantiable, @unchecked Sendable~public~36,19,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,67,20,6
	C~~Mid~Instantiable, @unchecked Sendable~public~31,19,24,50
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,47,6
	C~~B~Instantiable, @unchecked Sendable~public~47,45,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,57,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,51
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~20,48
	C~~Low~Instantiable, @unchecked Sendable~public~52
	C~~A~Instantiable, @unchecked Sendable~public~41,6,23,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,57,36
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: any LeafP^^    @Instantiated public let b: B^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, leaf: any LeafP) {^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let c: C^^    @Received public let leaf: any LeafP^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~95,9,36
	C~~B~Instantiable, @unchecked Sendable~public~99
	C~~Mid~Instantiable, @unchecked Sendable~public~59,15,50
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51
	C~~Mid~Instantiable, @unchecked Sendable~public~87,2,59
	C~~A~Instantiable, @unchecked Sendable~public~5,93,23,9,59
	C~~Mid~Instantiable, @unchecked Sendable~public~1,6
	C~~Low~Instantiable, @unchecked Sendable~public~28
	C~~A~Instantiable, @unchecked Sendable~public~36,41,9
	C~~Mid~Instantiable, @unchecked Sendable~public~37,2,3,44
	C~~A~Instantiable, @unchecked Sendable~public~5,23,38,44
	C~~C~Instantiable, @unchecked Sendable~public~40
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,15,41,50,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,70
	C~~B~Instantiable, @unchecked Sendable~public~84
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,9,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,59
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,23,38
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,15
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,27
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17,6
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,50,31,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,9,31
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~17
	C~~A~Instantiable, @unchecked Sendable~public~31,51
	C~~B~Instantiable, @unchecked Sendable~public~25,90
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,15
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,23,18
	C~~Low~Instantiable, @unchecked Sendable~public~87,6,59,4
	C~~A~Instantiable, @unchecked Sendable~public~51,23,9,59
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,23,38,44
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,92
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~20
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~51,14
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~19,24,49,50
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67
	C~~B~Instantiable, @unchecked Sendable~public~69,6
	C~~A~Instantiable, @unchecked Sendable~public~32,44
	C~~B~Instantiable, @unchecked Sendable~public~26,33
	C~~Mid~Instantiable, @unchecked Sendable~public~14,19,24
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~45,47,23,38,9
	C~~Mid~Instantiable, @unchecked Sendable~public~7,1,2
	C~~B~Instantiable, @unchecked Sendable~public~10,6,9
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2,3,50
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,36
	C~~A~Instantiable, @unchecked Sendable~public~79,9,36
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~73,29,53,14
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, onDone: @escaping @Sendable () -> Void, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.onDone = onDone^        self.reader = reader^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Forwarded public let onDone: @Sendable () -> Void^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^    }^^    @Received public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,57,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,66,6,4
	C~~A~Instantiable, @unchecked Sendable~public~42,23,38
	C~~Low~Instantiable, @unchecked Sendable~public~14,15,41,66,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~79
	C~~B~Instantiable, @unchecked Sendable~public~82,86
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,10,31
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,5,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~20,9,7
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~11
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,3,30
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~8
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,3,50,14
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: any LeafP) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: (any LeafP)?) {^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^    }^^    @Received public let anyCBuilder: ErasedInstantiator<(), AnyC>^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~15,50,31
	C~~A~Instantiable, @unchecked Sendable~public~41,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~87,2
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,23,59
	C~~B~Instantiable, @unchecked Sendable~public~93,9
	C~~Mid~Instantiable, @unchecked Sendable~public~15,57,6
	C~~B~Instantiable, @unchecked Sendable~public~25,9,7
	C~~Mid~Instantiable, @unchecked Sendable~public~37,2,3,6
	C~~A~Instantiable, @unchecked Sendable~public~5,23,38
	C~~Mid~Instantiable, @unchecked Sendable~public~37,2
	C~~A~Instantiable, @unchecked Sendable~public~36,5,23,38
	C~~B~Instantiable, @unchecked Sendable~public~40,6,33
	C~~Mid~Instantiable, @unchecked Sendable~public~44,19
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~36,51
	C~~B~Instantiable, @unchecked Sendable~public~10,56
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B) {^        self.b = b^    }^^    @Instantiated public let b: B^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,50,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,31
	C~~B~Instantiable, @unchecked Sendable~public~80,71
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,23
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~14,54,9
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~55
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~52,29,53
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,28,50
	C~~A~Instantiable, @unchecked Sendable~public~14,51,6
	C~~C~Instantiable, @unchecked Sendable~public~62
	C~~A~Instantiable, @unchecked Sendable~public~36,20,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,50
	C~~B~Instantiable, @unchecked Sendable~public~69,89
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,50,6,7
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,59
	C~~A~Instantiable, @unchecked Sendable~public~67,23,38,61
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~73,14
	C~~A~Instantiable, @unchecked Sendable~public~24,70,9,14
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~87,2,44
	C~~A~Instantiable, @unchecked Sendable~public~5,93,23,44
	C~~B~Instantiable, @unchecked Sendable~public~93,5,88
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~8,6
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,3
	C~~A~Instantiable, @unchecked Sendable~public~31,42,17,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,57
	C~~Low~Instantiable, @unchecked Sendable~public~44,1,2,50
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23,59
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,61
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,5,9
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,7,4
	C~~A~Instantiable, @unchecked Sendable~public~32,9,7
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~31,15
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,58
	C~~Mid~Instantiable, @unchecked Sendable~public~14,19,24,49,4
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~67
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,9,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,57,7
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,57,4
	C~~A~Instantiable, @unchecked Sendable~public~26
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, missing: (any MissingP)?) {^        self.c = c^        self.missing = missing^    }^^    @Instantiated public let c: C^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,50,4
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~14,25,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,6,31,4
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,6
	C~~Mid~Instantiable, @unchecked Sendable~public~15,57,59
	C~~B~Instantiable, @unchecked Sendable~public~64,60
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,59
	C~~A~Instantiable, @unchecked Sendable~public~42,17,9
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~7,1,2,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,10,6
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~85
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~15,6
	C~~A~Instantiable, @unchecked Sendable~public~24,7
	C~~B~Instantiable, @unchecked Sendable~public~25,11
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,9,14
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,57,6,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,36
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,17,23,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,23,9,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~46
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,49,6
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~5
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8,6
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,3
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,6,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,32,26,9
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~26,32
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Instantiated public let b: B^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~44,1
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,57
	C~~A~Instantiable, @unchecked Sendable~public~67,20,14
	C~~B~Instantiable, @unchecked Sendable~public~20,67,74
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~15,41,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,9,44
	C~~Mid~Instantiable, @unchecked Sendable~public~19,2
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,20
	C~~B~Instantiable, @unchecked Sendable~public~20,5
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~44,1,2
	C~~A~Instantiable, @unchecked Sendable~public~95,98,9
	C~~B~Instantiable, @unchecked Sendable~public~98,95
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,30,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~54
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,57,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~44,1
	C~~A~Instantiable, @unchecked Sendable~public~51,33
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,1,2,50
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~44,1,2,3,30
	C~~A~Instantiable, @unchecked Sendable~public~44,95,6
	C~~B~Instantiable, @unchecked Sendable~public~99,48
	C~~Mid~Instantiable, @unchecked Sendable~public~36,37,2,3,4
	C~~A~Instantiable, @unchecked Sendable~public~36,5,23,38,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,36
	C~~A~Instantiable, @unchecked Sendable~public~5,10,6,36
	C~~B~Instantiable, @unchecked Sendable~public~10,5,9
	C~~Low~Instantiable, @unchecked Sendable~public~15,41
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, count: Int, name: String) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.count = count^        self.name = name^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,41,53,31
	C~~A~Instantiable, @unchecked Sendable~public~42,31
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, count: Int, name: String, reader: Reader, leaf: Leaf?) {^        self.bBuilder = bBuilder^        self.count = count^        self.name = name^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~~Low~Instantiable, @unchecked Sendable~public~44,19,24,49
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,6,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19
	C~~A~Instantiable, @unchecked Sendable~public~20,9,59
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,26
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,6,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,7
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,2,31
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>?) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?, other: Leaf?) {^        self.anyABuilder = anyABuilder^        self.other = other^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf).self, onlyIfAvailable: true) public let other: Leaf?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,50,59
	C~~A~Instantiable, @unchecked Sendable~public~95,98,6
	C~~Mid~Instantiable, @unchecked Sendable~public~59,28,41
	C~~B~Instantiable, @unchecked Sendable~public~26,91
	C~~A~Instantiable, @unchecked Sendable~public~45,47
	C~~B~Instantiable, @unchecked Sendable~public~47,45,6,9,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~~Low~Instantiable, @unchecked Sendable~public~87,2,3
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,5,23
	C~~B~Instantiable, @unchecked Sendable~public~8,27
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,59
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,50,14
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~37,2,3
	C~~A~Instantiable, @unchecked Sendable~public~5,23,38,9,44
	C~~Low~Instantiable, @unchecked Sendable~public~73,29,53,59
	C~~A~Instantiable, @unchecked Sendable~public~32,70,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,20,7
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~31,54,9
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,49,50
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,67
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~1,2,3
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, leaf: Leaf?) {^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let anyCBuilder: ErasedInstantiator<(), AnyC>^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable(generateMock: .public)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,4
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,36
	C~~A~Instantiable, @unchecked Sendable~public~67,36
	C~~Low~Instantiable, @unchecked Sendable~public~36,15,57
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, bBuilder: Instantiator<B>, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~31,28,29
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,61
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~26
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,1,2
	C~~B~Instantiable, @unchecked Sendable~public~10,5,33
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~36,19,24
	C~~A~Instantiable, @unchecked Sendable~public~45,47,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,1,2,3,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~95,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~99,6
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~98
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~60
	C~~A~Instantiable, @unchecked Sendable~public~59,41,9
	C~~Low~Instantiable, @unchecked Sendable~public~59,28
	C~~A~Instantiable, @unchecked Sendable~public~24
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,50
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,19
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51,6,56
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,66,36
	C~~B~Instantiable, @unchecked Sendable~public~80,39
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~59,1,2,3,50
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader) {^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Received public let anyCBuilder: ErasedInstantiator<(), AnyC>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: true)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,7
	C~~A~Instantiable, @unchecked Sendable~public~16,6,7
	C~~B~Instantiable, @unchecked Sendable~public~17,11
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,4
	C~~A~Instantiable, @unchecked Sendable~public~44,51,6
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~44,37
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, count: Int, name: String) {^        self.b = b^        self.count = count^        self.name = name^    }^^    @Instantiated public let b: B^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: Instantiator<Leaf>?) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Instantiator<Leaf>).self, onlyIfAvailable: true) public let other: Instantiator<Leaf>?^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<A.ForwardedProperties, AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<A.ForwardedProperties, AnyA>?^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~36,19
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,51
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~20
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~97
	C~~Mid~Instantiable, @unchecked Sendable~public~76
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,6,23,38
	C~~A~Instantiable, @unchecked Sendable~public~51,7
	C~~Mid~Instantiable, @unchecked Sendable~public~77,2,36
	C~~A~Instantiable, @unchecked Sendable~public~5,78,70,43
	C~~B~Instantiable, @unchecked Sendable~public~78,5
	C~~Mid~Instantiable, @unchecked Sendable~public~31,28,29,53,50
	C~~B~Instantiable, @unchecked Sendable~public~54,58
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,29,57,4
	C~~A~Instantiable, @unchecked Sendable~public~32,26,44
	C~~B~Instantiable, @unchecked Sendable~public~26,32,33
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~24
	C~generateDependencyTree: true, generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,41,66,57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~80,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,70,9,7
	C~~B~Instantiable, @unchecked Sendable~public~84,6
	C~~A~Instantiable, @unchecked Sendable~public~45,47,6
	C~~B~Instantiable, @unchecked Sendable~public~47,45,9,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,50,7
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, reader: Reader, leaf: LazilyInstantiated<Leaf>) {^        self.bLazy = bLazy^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~14,28,50,6
	C~~B~Instantiable, @unchecked Sendable~public~25,27
	C~~Mid~Instantiable, @unchecked Sendable~public~15,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Instantiated public let b: B^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, other: SendableLazilyInstantiated<Leaf>) {^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableLazilyInstantiated<Leaf>.self) public let other: SendableLazilyInstantiated<Leaf>^}
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~28,29,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~63,31
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~62,6,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~59,67,9
	C~~A~Instantiable, @unchecked Sendable~public~67,31
	C~~B~Instantiable, @unchecked Sendable~public~69,58
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,49,57
	C~~A~Instantiable, @unchecked Sendable~public~22
	C~~Low~Instantiable, @unchecked Sendable~public~19,44,4
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, reader: Reader, leaf: Instantiator<Leaf>) {^        self.b = b^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,57,6,31
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~32
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28,41
	C~~A~Instantiable, @unchecked Sendable~public~42,56
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,49,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,6,33
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,50,6
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~59,1,2
	C~~A~Instantiable, @unchecked Sendable~public~95,9
	C~~B~Instantiable, @unchecked Sendable~public~98
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~87,2,59
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5,93,23,33
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>, count: Int, name: String) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.count = count^        self.name = name^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, missing: (any MissingP)?, gone: Leaf?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.gone = gone^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~76,29
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,44
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~26,32,6,33
	C~~A~Instantiable, @unchecked Sendable~public~67,7
	C~~B~Instantiable, @unchecked Sendable~public~20,6,85
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,19,50
	C~~A~Instantiable, @unchecked Sendable~public~51,9
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,66,50
	C~~B~Instantiable, @unchecked Sendable~public~80,6,9,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,6
	C~~B~Instantiable, @unchecked Sendable~public~10,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,19,57
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,30
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8,61
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~36,1,2,3,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,6,56
	C~~Low~Instantiable, @unchecked Sendable~public~15,14
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~17,9,14
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,57,6,59
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~1,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,9,14
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~98
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~86
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,24,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,67,23
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,50,31,4
	C~~A~Instantiable, @unchecked Sendable~public~79,64
	C~~B~Instantiable, @unchecked Sendable~public~64,79,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,19
	C~~B~Instantiable, @unchecked Sendable~public~47,9
	C~~Mid~Instantiable, @unchecked Sendable~public~7,1,2,3
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, anyBBuilder: ErasedInstantiator<(), AnyB>, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,15,57,4
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Leaf>) {^        self.bLazy = bLazy^        self.leaf = leaf^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Received public let leaf: SendableLazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, other: Instantiator<Leaf>) {^        self.anyABuilder = anyABuilder^        self.other = other^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self) public let other: Instantiator<Leaf>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~73,29,53
	C~~A~Instantiable, @unchecked Sendable~public~32,70,9,14
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~36,1,2,4
	C~~A~Instantiable, @unchecked Sendable~public~36,5,10
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,31
	C~~A~Instantiable, @unchecked Sendable~public~51,9,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,6
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~64
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,59,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,59
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,68
	C~~Mid~Instantiable, @unchecked Sendable~public~7,15,41
	C~~A~Instantiable, @unchecked Sendable~public~7,42,17,23
	C~~B~Instantiable, @unchecked Sendable~public~17,42,33
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,50,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,19,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,74
	C~~B~Instantiable, @unchecked Sendable~public~17,9,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,30
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,57,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5,9,7
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?) {^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,49
	C~~A~Instantiable, @unchecked Sendable~public~67,70
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?, missing: (any MissingP)?) {^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19,24,49
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: Instantiator<B>^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>) {^        self.cBuilder = cBuilder^    }^^    @Received public let cBuilder: Instantiator<C>^}
	R~@Instantiable(generateMock: .public)^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,20,61
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,31
	C~~Mid~Instantiable, @unchecked Sendable~public~59,1
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, other: Leaf?) {^        self.bLazy = bLazy^        self.other = other^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self, onlyIfAvailable: true) public let other: Leaf?^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~76,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,24,23,38
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~75,89
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,19,24,49
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~7,67,23,9
	C~~Mid~Instantiable, @unchecked Sendable~public~44,28
	C~~A~Instantiable, @unchecked Sendable~public~44,51
	C~~B~Instantiable, @unchecked Sendable~public~26,65
	C~~Mid~Instantiable, @unchecked Sendable~public~19,14
	C~~A~Instantiable, @unchecked Sendable~public~20,9,14
	C~~Mid~Instantiable, @unchecked Sendable~public~36,1,2,3,6
	C~~A~Instantiable, @unchecked Sendable~public~31,20,23,38,9
	C~~A~Instantiable, @unchecked Sendable~public~44,51,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~7,41
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~44,19,50,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,23
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,23,9,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,24,50
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~36,15,41
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23,38
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,59
	C~~A~Instantiable, @unchecked Sendable~public~32,26,33
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~14,1,2,3
	C~~B~Instantiable, @unchecked Sendable~public~8,74
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~98
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,10,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~26
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,7
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,6,7
	C~~A~Instantiable, @unchecked Sendable~public~45,7
	C~~B~Instantiable, @unchecked Sendable~public~47,21
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,57
	C~~A~Instantiable, @unchecked Sendable~public~62
	C~~A~Instantiable, @unchecked Sendable~public~26,9,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,6
	C~~B~Instantiable, @unchecked Sendable~public~10,9,44
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,32
	C~~B~Instantiable, @unchecked Sendable~public~54,61
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~73,29,6,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~63,72,70,9
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~72,63
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,50
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: any LeafP) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: (any LeafP)?) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self, onlyIfAvailable: true) public let other: (any LeafP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~59,15,41,66,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~59,42
	C~~B~Instantiable, @unchecked Sendable~public~80,6,60
	C~~Mid~Instantiable, @unchecked Sendable~public~1,50,6
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2,14
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, missing: (any MissingP)?, leaf: (any LeafP)?) {^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,70,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,23,38
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,28
	C~~A~Instantiable, @unchecked Sendable~public~59,16
	C~~B~Instantiable, @unchecked Sendable~public~26,6,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~36,52,29
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~32,23
	C~~B~Instantiable, @unchecked Sendable~public~55,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,9,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~52,29,53
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,23
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,14
	C~~A~Instantiable, @unchecked Sendable~public~67,20,70,9,14
	C~~A~Instantiable, @unchecked Sendable~public~51,23,38,44
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,57,6
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, leaf: LazilyInstantiated<Leaf>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~~B~Instantiable, @unchecked Sendable~public~10,89
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,24
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,30
	C~~A~Instantiable, @unchecked Sendable~public~59,42
	C~~B~Instantiable, @unchecked Sendable~public~17,6,61
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,76,29,53
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, count: Int, name: String) {^        self.anyBBuilder = anyBBuilder^        self.count = count^        self.name = name^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, other: Leaf?) {^        self.anyCBuilder = anyCBuilder^        self.other = other^    }^^    @Received public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self, onlyIfAvailable: true) public let other: Leaf?^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>^}
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, b: B, missing: (any MissingP)?) {^        self.leaf = leaf^        self.b = b^        self.missing = missing^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, reader: Reader) {^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,45,23,38
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~47,85
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~20,9,44
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,44,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,57,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,15
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51,6
	C~~B~Instantiable, @unchecked Sendable~public~25,56
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,57,6,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24
	C~~Low~Instantiable, @unchecked Sendable~public~76,29,53,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,6,23,38,9,7
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,53,6
	C~~A~Instantiable, @unchecked Sendable~public~32,59
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~59,1,2
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,95,98
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~98,95,61
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,4
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,70,44
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,88
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~26,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~31,28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,30
	C~~A~Instantiable, @unchecked Sendable~public~7,32,26
	C~~B~Instantiable, @unchecked Sendable~public~26,32,9
	C~~A~Instantiable, @unchecked Sendable~public~51,6
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: SendableLazilyInstantiated<B>, missing: (any MissingP)?, count: Int) {^        self.bLazy = bLazy^        self.missing = missing^        self.count = count^    }^^    @Instantiated public let bLazy: SendableLazilyInstantiated<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Forwarded public let count: Int^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<Int, AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: SendableErasedInstantiator<Int, AnyA>?^}
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19,24,49,57,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,58
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~69
	C~~Mid~Instantiable, @unchecked Sendable~public~1,14
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,36
	C~~A~Instantiable, @unchecked Sendable~public~32,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,1,2
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,6,9
	C~~A~Instantiable, @unchecked Sendable~public~44,5
	C~~B~Instantiable, @unchecked Sendable~public~10,6,65
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~44,1,2
	C~~Mid~Instantiable, @unchecked Sendable~public~44,28,41
	C~~A~Instantiable, @unchecked Sendable~public~44,42,26,6,9
	C~~B~Instantiable, @unchecked Sendable~public~26,42
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,51
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~36,15,41,66
	C~~A~Instantiable, @unchecked Sendable~public~36,42,70
	C~~B~Instantiable, @unchecked Sendable~public~80,56
	C~~Low~Instantiable, @unchecked Sendable~public~14,15,41,6
	C~~A~Instantiable, @unchecked Sendable~public~14,42,17,23,38,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~59,19
	C~~A~Instantiable, @unchecked Sendable~public~59,51,23,38,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,19,24,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,9,14
	C~~B~Instantiable, @unchecked Sendable~public~80,6
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, b: B, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.b = b^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,66
	C~~A~Instantiable, @unchecked Sendable~public~36,42
	C~~Low~Instantiable, @unchecked Sendable~public~87
	C~~A~Instantiable, @unchecked Sendable~public~16,23
	C~~C~Instantiable, @unchecked Sendable~public~96
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,57,4
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,17
	C~~B~Instantiable, @unchecked Sendable~public~17,42,9,31
	C~~Mid~Instantiable, @unchecked Sendable~public~31,28,29
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~63
	C~~B~Instantiable, @unchecked Sendable~public~62,33
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,24,3
	C~~A~Instantiable, @unchecked Sendable~public~67,44
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~1,2,30,4
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, missing: (any MissingP)?) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.missing = missing^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,57,4
	C~~B~Instantiable, @unchecked Sendable~public~10,5,9,59
	C~~A~Instantiable, @unchecked Sendable~public~36,42,17,23,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~36,15,41
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,66,31
	C~~B~Instantiable, @unchecked Sendable~public~82,6,33
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,23,38,9,44
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~15,41,4
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, missing: (any MissingP)?) {^        self.bBuilder = bBuilder^        self.missing = missing^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,52,41,53
	C~~A~Instantiable, @unchecked Sendable~public~42,23,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,6
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,57,14
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~52,29,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,55,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~55,32,6
	C~~Low~Instantiable, @unchecked Sendable~public~15,6
	C~~A~Instantiable, @unchecked Sendable~public~7,24,23,38
	C~~B~Instantiable, @unchecked Sendable~public~25,21
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,50,6
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?, missing: (any MissingP)?) {^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,15,41
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,42,17,9
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~86
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~44,28,6
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15
	C~~A~Instantiable, @unchecked Sendable~public~44,17,6,23,9
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~36,87,6
	C~~A~Instantiable, @unchecked Sendable~public~93,23,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~92
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~44,28,29,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,32,9
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~7,19,24
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,6
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~14,19,24
	C~~B~Instantiable, @unchecked Sendable~public~20,6,86
	C~~Mid~Instantiable, @unchecked Sendable~public~7,28,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,29,50
	C~~A~Instantiable, @unchecked Sendable~public~63,62,59
	C~~B~Instantiable, @unchecked Sendable~public~62,63,61
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,14
	C~~A~Instantiable, @unchecked Sendable~public~67,6,18
	C~~Mid~Instantiable, @unchecked Sendable~public~19,57,7
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: LazilyInstantiated<Leaf>) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?, leaf: LazilyInstantiated<Leaf>?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,23,38,68
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,6
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~36,19,24
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~45,23
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~47,56
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,6,14
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,14
	C~~B~Instantiable, @unchecked Sendable~public~26,74
	C~~Low~Instantiable, @unchecked Sendable~public~28,31,4
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,66,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, reader: Reader) {^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~76,14
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>, count: Int, name: String, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.count = count^        self.name = name^        self.reader = reader^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,23,9,36
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,36,4
	C~~Low~Instantiable, @unchecked Sendable~public~1,30,36
	C~~A~Instantiable, @unchecked Sendable~public~10,9,36
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~20,6
	C~~Mid~Instantiable, @unchecked Sendable~public~31,1,50
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,29,57
	C~~A~Instantiable, @unchecked Sendable~public~32,26
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28,29
	C~~B~Instantiable, @unchecked Sendable~public~26,32,43
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~31,15,50
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~31,24,6,9
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, missing: (any MissingP)?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~B~Instantiable, @unchecked Sendable~public~7,20,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,50,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,31
	C~~B~Instantiable, @unchecked Sendable~public~8,6,90
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,49,6,14
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>, reader: Reader) {^        self.cBuilder = cBuilder^        self.reader = reader^    }^^    @Received public let cBuilder: Instantiator<C>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,9,59
	C~~Low~Instantiable, @unchecked Sendable~public~59,28,29
	C~~B~Instantiable, @unchecked Sendable~public~26,32,91
	C~~Mid~Instantiable, @unchecked Sendable~public~1,30,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,6
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,41,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17,31
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42,61
	C~~A~Instantiable, @unchecked Sendable~public~20,23
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,4
	C~~Mid~Instantiable, @unchecked Sendable~public~44,1
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,51,6,9
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~15,41,66,36
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,70
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: Leaf?) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~~Low~Instantiable, @unchecked Sendable~public~37,2
	C~~A~Instantiable, @unchecked Sendable~public~5,40,23,38
	C~~B~Instantiable, @unchecked Sendable~public~40,5
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,30,36
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,9,36
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~36,19,24,50,6
	C~~Mid~Instantiable, @unchecked Sendable~public~1
	C~~B~Instantiable, @unchecked Sendable~public~44,10,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~44,15,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,51,23
	C~~B~Instantiable, @unchecked Sendable~public~64,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~0,4
	C~~B~Instantiable, @unchecked Sendable~public~10,74
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~14,26,9
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~14,28
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~14,5
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~59,28,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,68
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,30
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42,9,7
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,20,70,7
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,29,66,50
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Leaf^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>) {^        self.cBuilder = cBuilder^    }^^    @Received public let cBuilder: SendableInstantiator<C>^}
	C~~Low~Instantiable, @unchecked Sendable~public~36,28,29,53
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~36,63
	C~~B~Instantiable, @unchecked Sendable~public~101,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41
	C~~B~Instantiable, @unchecked Sendable~public~17,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~52,59,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,23
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~81
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~60
	C~~Mid~Instantiable, @unchecked Sendable~public~44,19,24,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,9
	C~~Mid~Instantiable, @unchecked Sendable~public~59,87,6
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^}
	C~~A~Instantiable, @unchecked Sendable~public~32,26,9,44
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,50,6
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,67,9,44
	C~~A~Instantiable, @unchecked Sendable~public~22,70
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,19,57,6
	C~~Low~Instantiable, @unchecked Sendable~public~77,2
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,70
	C~~B~Instantiable, @unchecked Sendable~public~31,78,9
	C~~Low~Instantiable, @unchecked Sendable~public~59,15,50
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,47,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~48
	C~~Mid~Instantiable, @unchecked Sendable~public~59,1,2
	C~~A~Instantiable, @unchecked Sendable~public~59,5,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,44,4
	C~~A~Instantiable, @unchecked Sendable~public~42,6
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~44,77
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,16,70,9
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~100
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~77,44
	C~~A~Instantiable, @unchecked Sendable~public~78,70,9,44
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,50
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,51,6,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,50
	C~~A~Instantiable, @unchecked Sendable~public~10
	C~~B~Instantiable, @unchecked Sendable~public~17,43
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,36
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73,14,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,6,70,9,14
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~42
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~44,80,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28,29,4
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~44,1,2,57,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~44,5
	C~~B~Instantiable, @unchecked Sendable~public~10,92
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~44,1,50
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>) {^        self.bLazy = bLazy^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^}
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~31,15,57
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,71
	C~~B~Instantiable, @unchecked Sendable~public~31,25,9
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,57
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,57,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,9,59
	C~~Mid~Instantiable, @unchecked Sendable~public~1,57,31,4
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,30
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~63,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~101
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~62
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,3
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,57
	C~~A~Instantiable, @unchecked Sendable~public~36,67,6
	C~~B~Instantiable, @unchecked Sendable~public~20,56
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, missing: (any MissingP)?) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, gone: Leaf?) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.gone = gone^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2,6,59,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,10,59
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,19,57
	C~~A~Instantiable, @unchecked Sendable~public~31,51,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,28,29,53,30
	C~~A~Instantiable, @unchecked Sendable~public~31,32,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~87,2,3
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,5,23
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8,9
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~93
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~7,51,6,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~20
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,53
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,32,9
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~31,15
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,41,53,14
	C~~A~Instantiable, @unchecked Sendable~public~42,18
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~14,20,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,4
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>?, reader: Reader, leaf: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>?^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,59
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,15,41,66
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,15,41,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,79,64
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~64,79,6,27
	C~~Low~Instantiable, @unchecked Sendable~public~14,19,24,49
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,67,6
	C~~B~Instantiable, @unchecked Sendable~public~69,86
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2,36
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,10,36
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~73
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24,70
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~84
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,50,4
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~7,19,50
	C~~A~Instantiable, @unchecked Sendable~public~7,51
	C~~B~Instantiable, @unchecked Sendable~public~20,21
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~42
	C~~B~Instantiable, @unchecked Sendable~public~59,80,6,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, missing: (any MissingP)?, reader: Reader) {^        self.aBuilder = aBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,30,4
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,6,9,14
	C~~Mid~Instantiable, @unchecked Sendable~public~36,19,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~20,9
	C~~A~Instantiable, @unchecked Sendable~public~24,9,36
	C~~Mid~Instantiable, @unchecked Sendable~public~15,57,31
	C~~B~Instantiable, @unchecked Sendable~public~25,6,58
	C~~A~Instantiable, @unchecked Sendable~public~79,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~31,15,41
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,50,6
	C~~A~Instantiable, @unchecked Sendable~public~51,70,9,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,51
	C~~B~Instantiable, @unchecked Sendable~public~25,92
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,14,4
	C~~A~Instantiable, @unchecked Sendable~public~10,9,14
	C~~A~Instantiable, @unchecked Sendable~public~14,42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,30,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,57,6,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~20,61
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~14,15,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24,18
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,29,57,44
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,50
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,50,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~55,23
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~52
	C~~A~Instantiable, @unchecked Sendable~public~55,23
	C~~A~Instantiable, @unchecked Sendable~public~42,9,59
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,24,3,4
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: Instantiator<B>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~26
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,30,6,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,10,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10,5,33
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~28,29,30
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~62
	C~~A~Instantiable, @unchecked Sendable~public~32,23,38
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~76,29,53,4
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~19,6,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,70,7
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B) {^        self.b = b^    }^^    @Instantiated public let b: B^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,51
	C~~B~Instantiable, @unchecked Sendable~public~98,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,50
	C~~A~Instantiable, @unchecked Sendable~public~32,6
	C~~B~Instantiable, @unchecked Sendable~public~31,54,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,6,59
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,9
	C~~Low~Instantiable, @unchecked Sendable~public~15,4
	C~~A~Instantiable, @unchecked Sendable~public~64,23
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>, count: Int, name: String) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.count = count^        self.name = name^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, other: Leaf?) {^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self, onlyIfAvailable: true) public let other: Leaf?^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,2,30
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10,5
	C~~A~Instantiable, @unchecked Sendable~public~36,51,70
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,50,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24,31
	C~~B~Instantiable, @unchecked Sendable~public~10,61
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29
	C~~Mid~Instantiable, @unchecked Sendable~public~59,19,50
	C~~A~Instantiable, @unchecked Sendable~public~59,51
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,31
	C~~B~Instantiable, @unchecked Sendable~public~20,61
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~36,1,2,3
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~39
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, leaf: Leaf) {^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^    }^^    @Received public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,32
	C~~B~Instantiable, @unchecked Sendable~public~54,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,28,29,53
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~36,51
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,9
	C~~Low~Instantiable, @unchecked Sendable~public~28,57
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: SendableLazilyInstantiated<B>) {^        self.bLazy = bLazy^    }^^    @Instantiated public let bLazy: SendableLazilyInstantiated<B>^}
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Received public let bBuilder: SendableInstantiator<B>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,50,6
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,6,59,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, onDone: @escaping @Sendable () -> Void, gone: Leaf?) {^        self.bBuilder = bBuilder^        self.onDone = onDone^        self.gone = gone^    }^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,49
	C~~A~Instantiable, @unchecked Sendable~public~67,23,38
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,41,59
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~79,59
	C~~B~Instantiable, @unchecked Sendable~public~62,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,20,6
	C~~A~Instantiable, @unchecked Sendable~public~42,61
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,15,41,6
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~32
	C~~Low~Instantiable, @unchecked Sendable~public~14,28,57
	C~~B~Instantiable, @unchecked Sendable~public~25,74
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,57,14
	C~~B~Instantiable, @unchecked Sendable~public~54,18
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B) {^        self.b = b^    }^^    @Instantiated public let b: B^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, c: C, reader: Reader) {^        self.leaf = leaf^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let leaf: any LeafP^^    @Instantiated public let c: C^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~15,41,66
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~80
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,30,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,9,7
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~80
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,7
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,26,9
	C~~A~Instantiable, @unchecked Sendable~public~36,51
	C~~B~Instantiable, @unchecked Sendable~public~17,97
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2,3,31
	C~~A~Instantiable, @unchecked Sendable~public~95
	C~~B~Instantiable, @unchecked Sendable~public~99,33
	C~~A~Instantiable, @unchecked Sendable~public~44,45,47
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,57,6
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,4
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,31
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let leaf: Leaf^}
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~90
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,57,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,15,41,57
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>?, leaf: SendableLazilyInstantiated<Leaf>?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?, missing: (any MissingP)?) {^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~A~Instantiable, @unchecked Sendable~public~67,6,23,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,31
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~59,15,41,50
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: SendableInstantiator<B>, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,57,6
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~44,1,2,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~95,98,48
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~98,95
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~17
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,57
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,7
	C~~B~Instantiable, @unchecked Sendable~public~10,6,89
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,6,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~79
	C~~B~Instantiable, @unchecked Sendable~public~82,9,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,4
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~73
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,70
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,9,31
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~84
	C~~Low~Instantiable, @unchecked Sendable~public~19,50,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: Leaf?) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, gone: Leaf?) {^        self.c = c^        self.gone = gone^    }^^    @Instantiated public let c: C^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,57,59
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10,6,9
	C~~B~Instantiable, @unchecked Sendable~public~10,6
	C~~Low~Instantiable, @unchecked Sendable~public~1,2,4
	C~~A~Instantiable, @unchecked Sendable~public~95,98
	C~~Mid~Instantiable, @unchecked Sendable~public~44,87
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,23
	C~~A~Instantiable, @unchecked Sendable~public~24,68
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~59,15
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~15,41,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,23
	C~~B~Instantiable, @unchecked Sendable~public~8,9,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,28,29,53,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,50,6
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~76
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, b: B, count: Int, name: String) {^        self.leaf = leaf^        self.b = b^        self.count = count^        self.name = name^    }^^    @Instantiated public let leaf: any LeafP^^    @Instantiated public let b: B^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable(generateMock: true)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<A.ForwardedProperties, AnyA>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,57,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,20,9,7
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,66,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,70
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,23,38
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,6
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~19,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,9,36
	C~~Low~Instantiable, @unchecked Sendable~public~19
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,9,31
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,6
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,50
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,1,2,30
	C~~B~Instantiable, @unchecked Sendable~public~98,33
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15
	C~~A~Instantiable, @unchecked Sendable~public~17,23
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, count: Int) {^        self.b = b^        self.count = count^    }^^    @Instantiated public let b: B^^    @Forwarded public let count: Int^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, missing: (any MissingP)?, gone: Leaf?) {^        self.c = c^        self.missing = missing^        self.gone = gone^    }^^    @Instantiated public let c: C^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28,57,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,31
	C~~B~Instantiable, @unchecked Sendable~public~17,90
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~47
	C~~A~Instantiable, @unchecked Sendable~public~14,24
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~87,2
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,93,23
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~93,5,9,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,31,4
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~28,29,53,6,14
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~54,9
	C~~Mid~Instantiable, @unchecked Sendable~public~59,15,41,30
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~42,17
	C~~B~Instantiable, @unchecked Sendable~public~17,42,6,60
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,70,59
	C~~B~Instantiable, @unchecked Sendable~public~25,6,68
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,6,4
	C~~A~Instantiable, @unchecked Sendable~public~42,70,14
	C~~B~Instantiable, @unchecked Sendable~public~17,27
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,66,31
	C~~A~Instantiable, @unchecked Sendable~public~42,23,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~76,29,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,23,38
	C~~Low~Instantiable, @unchecked Sendable~public~7,19,2
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, aBuilder: Instantiator<A>) {^        self.anyBBuilder = anyBBuilder^        self.aBuilder = aBuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let aBuilder: Instantiator<A>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: LazilyInstantiated<Leaf>) {^        self.aBuilder = aBuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let leaf: LazilyInstantiated<Leaf>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,44
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,65
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,29,66
	C~~A~Instantiable, @unchecked Sendable~public~59,32,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,29,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,17,23,38
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17,32,74
	C~~A~Instantiable, @unchecked Sendable~public~17
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~36,22
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,44,4
	C~~A~Instantiable, @unchecked Sendable~public~17,33
	C~~Mid~Instantiable, @unchecked Sendable~public~19,44,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,44
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, count: Int, name: String) {^        self.bBuilder = bBuilder^        self.count = count^        self.name = name^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, reader: Reader, leaf: Leaf?) {^        self.aBuilder = aBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,19,24
	C~~B~Instantiable, @unchecked Sendable~public~20,67,18
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, reader: Reader, leaf: any LeafP) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>) {^        self.cBuilder = cBuilder^    }^^    @Received public let cBuilder: Instantiator<C>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,14
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~73,59
	C~~A~Instantiable, @unchecked Sendable~public~16,70,9
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~20,6
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~44,15,50
	C~~A~Instantiable, @unchecked Sendable~public~59,51,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,41,53,6
	C~~A~Instantiable, @unchecked Sendable~public~44,42
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,57
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,14,4
	C~~A~Instantiable, @unchecked Sendable~public~95,98,6,9,14
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,57,6,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~67,9,59
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~31,1,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,16,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,41,23
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,15,6
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,57,6,14
	C~~A~Instantiable, @unchecked Sendable~public~26,9
	C~~A~Instantiable, @unchecked Sendable~public~5,20,23,38,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~31,19,2
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,9,44
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~98
	C~~B~Instantiable, @unchecked Sendable~public~59,25,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~31,1,6,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,10,31
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,44
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,50,44
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>?) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received(onlyIfAvailable: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>?, gone: Leaf?) {^        self.anyCBuilder = anyCBuilder^        self.gone = gone^    }^^    @Received(onlyIfAvailable: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>?^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	R~@Instantiable^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>?) {^        self.anyABuilder = anyABuilder^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>?^}
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, missing: (any MissingP)?, leaf: SendableLazilyInstantiated<Leaf>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.leaf = leaf^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,1,2,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~31,5,10,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>?, leaf: Leaf?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~28,6,31
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,49,6,4
	C~~A~Instantiable, @unchecked Sendable~public~67,23,59
	C~~B~Instantiable, @unchecked Sendable~public~69,61
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~76,59,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,23,38
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~75
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,44
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~36,19,24,49
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~69,9
	C~~Low~Instantiable, @unchecked Sendable~public~14,19
	C~~A~Instantiable, @unchecked Sendable~public~20,6,86
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,14
	C~~B~Instantiable, @unchecked Sendable~public~8,6,74
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,57,59,4
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,6,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~20,70,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~36,73,29,53
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~36,32,70,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~54,6
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~84
	C~generateMock: true~Reader~Instantiable, @unchecked Sendable~public~56
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,57,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,42,17,6,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,6,31
	C~~A~Instantiable, @unchecked Sendable~public~67,23,38,31
	C~~B~Instantiable, @unchecked Sendable~public~20,90
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,76
	C~~A~Instantiable, @unchecked Sendable~public~14,75,23,38,9
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,57,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,47,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,30,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,61
	C~~Mid~Instantiable, @unchecked Sendable~public~14,15,57
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~16,74
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,1
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,57
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,59
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,59
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,29,50,4
	R~@Instantiable(generateDependencyTree: true, generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, missing: (any MissingP)?) {^        self.anyBBuilder = anyBBuilder^        self.missing = missing^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,57
	C~~Low~Instantiable, @unchecked Sendable~public~14,19,24,6,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,47
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~32,23,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~52,29,53,44,4
	C~~Mid~Instantiable, @unchecked Sendable~public~36,1,57
	C~~A~Instantiable, @unchecked Sendable~public~36,51,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,50
	C~~A~Instantiable, @unchecked Sendable~public~42,17
	C~~B~Instantiable, @unchecked Sendable~public~59,17,42,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~31,42
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,24,50,14,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,9,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~47
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,50
	C~~A~Instantiable, @unchecked Sendable~public~7,42
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~87,2,3
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, anyBBuilder: ErasedInstantiator<(), AnyB>, count: Int, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.count = count^        self.reader = reader^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Forwarded public let count: Int^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: .public)^public struct C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^}
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,50,6,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,57,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,50
	C~~A~Instantiable, @unchecked Sendable~public~22,36
	C~~B~Instantiable, @unchecked Sendable~public~26,56
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,4
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~5,44
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,6,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,9,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,50,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,17,71
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~1,2,3
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,20
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~20,67,6
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24
	C~~Low~Instantiable, @unchecked Sendable~public~28,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,9,31
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Instantiated public let bBuilder: Instantiator<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: Leaf?) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self, onlyIfAvailable: true) public let other: Leaf?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,50,59
	C~~A~Instantiable, @unchecked Sendable~public~42,17,6,59
	C~~B~Instantiable, @unchecked Sendable~public~17,42,68
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~44,1,2,4
	C~~A~Instantiable, @unchecked Sendable~public~5,6,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~17
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2,30,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,6,44
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: Instantiator<Leaf>) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,26
	C~~B~Instantiable, @unchecked Sendable~public~26,32,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,19,24,4
	C~~A~Instantiable, @unchecked Sendable~public~67,20,23,33
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,19,24,49
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5,31
	C~~B~Instantiable, @unchecked Sendable~public~8,90
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~7,1
	C~~A~Instantiable, @unchecked Sendable~public~7,51,6
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,59
	C~~A~Instantiable, @unchecked Sendable~public~67,20,9,59
	C~~Mid~Instantiable, @unchecked Sendable~public~15,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,57,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~20,6,9
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: LazilyInstantiated<Leaf>) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: LazilyInstantiated<Leaf>?) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (LazilyInstantiated<Leaf>).self, onlyIfAvailable: true) public let other: LazilyInstantiated<Leaf>?^}
	C~~Low~Instantiable, @unchecked Sendable~public~59,37,2
	C~~A~Instantiable, @unchecked Sendable~public~59,5,40,23,38
	C~~B~Instantiable, @unchecked Sendable~public~40,5,33
	C~~Mid~Instantiable, @unchecked Sendable~public~36,15
	C~~A~Instantiable, @unchecked Sendable~public~51,23,38,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~59,28,30,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,62,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, reader: Reader, leaf: Instantiator<Leaf>) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,50,4
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,50
	C~~B~Instantiable, @unchecked Sendable~public~14,10,5,6,9
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~14,37,6
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~40,23,38,86
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,23,38,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~36,1,30
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,57,59
	C~~A~Instantiable, @unchecked Sendable~public~64,61
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,16,70,9
	C~~B~Instantiable, @unchecked Sendable~public~64,6
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~15,41,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,36
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: SendableLazilyInstantiated<Leaf>) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableLazilyInstantiated<Leaf>.self) public let other: SendableLazilyInstantiated<Leaf>^}
	R~@Instantiable(generateMock: .public)^public struct C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~44,19
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,20,70,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,30,36
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~62,9
	C~~A~Instantiable, @unchecked Sendable~public~31,32
	C~~B~Instantiable, @unchecked Sendable~public~26,61
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,31
	C~~A~Instantiable, @unchecked Sendable~public~95,98,9,31
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,30,44
	C~~A~Instantiable, @unchecked Sendable~public~51,44
	C~~A~Instantiable, @unchecked Sendable~public~5,9,59
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~1,2,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,50,6,36
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,36
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~62
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,44
	C~~A~Instantiable, @unchecked Sendable~public~32,26,6,9,44
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,19,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,36,4
	C~~B~Instantiable, @unchecked Sendable~public~17,60
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,15,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>?, aBuilder: SendableInstantiator<A>?, leaf: Leaf) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?, bBuilder: SendableInstantiator<B>?, gone: Leaf?) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.gone = gone^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~~Low~Instantiable, @unchecked Sendable~public~28,6
	C~~Mid~Instantiable, @unchecked Sendable~public~31,1,2,3
	C~~A~Instantiable, @unchecked Sendable~public~95,90
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~31,28
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~26,71
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,70
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,30
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,30,4
	C~~A~Instantiable, @unchecked Sendable~public~14,16,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,52,29
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,55,23,58
	C~~B~Instantiable, @unchecked Sendable~public~55,32
	C~~Mid~Instantiable, @unchecked Sendable~public~44,15,41,57
	C~~A~Instantiable, @unchecked Sendable~public~44,42,17
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, bBuilder: SendableInstantiator<B>, count: Int, name: String, reader: Reader) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.count = count^        self.name = name^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,4
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~24,7
	C~~B~Instantiable, @unchecked Sendable~public~69,9,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,17,23,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17,42,33
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,6,14
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, leaf: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,6
	C~~Low~Instantiable, @unchecked Sendable~public~31,15,41,66,57
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, bBuilder: SendableInstantiator<B>?, missing: (any MissingP)?) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.missing = missing^    }^^    @Instantiated public let leaf: Leaf^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>?, reader: Reader) {^        self.cBuilder = cBuilder^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let cBuilder: SendableInstantiator<C>?^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~15
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,3
	C~~B~Instantiable, @unchecked Sendable~public~8,9,14
	C~~A~Instantiable, @unchecked Sendable~public~16,6,23,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,6,59
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,42,6
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~80,9
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~44,19
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,16,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~63,62
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,29
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2,44,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,10,44
	C~~B~Instantiable, @unchecked Sendable~public~10,5,65
	C~~Low~Instantiable, @unchecked Sendable~public~19,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,24
	C~~B~Instantiable, @unchecked Sendable~public~20,85
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,50
	C~~B~Instantiable, @unchecked Sendable~public~31,20,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,50,7
	C~~A~Instantiable, @unchecked Sendable~public~42,74
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,14
	C~~Low~Instantiable, @unchecked Sendable~public~28,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: Leaf^^    @Instantiated public let b: B^}
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,4
	C~~A~Instantiable, @unchecked Sendable~public~14,32,26,9
	C~~B~Instantiable, @unchecked Sendable~public~69,88
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~52
	C~~A~Instantiable, @unchecked Sendable~public~31,24,6
	C~~Low~Instantiable, @unchecked Sendable~public~31,73,29
	C~~A~Instantiable, @unchecked Sendable~public~32,70
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,7
	C~~Mid~Instantiable, @unchecked Sendable~public~1,57,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,1,2,4
	C~~A~Instantiable, @unchecked Sendable~public~36,5
	C~~B~Instantiable, @unchecked Sendable~public~10,6,33
	C~~A~Instantiable, @unchecked Sendable~public~14,10,9
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,50,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,20,59
	C~~B~Instantiable, @unchecked Sendable~public~20,67,68
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~31,1,24,3,6
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,19,24,49
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,67,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~69,91
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,10,7
	C~~Mid~Instantiable, @unchecked Sendable~public~31,15,41,66,50,4
	C~~B~Instantiable, @unchecked Sendable~public~80,90
	C~~Low~Instantiable, @unchecked Sendable~public~59,28,30,6
	C~~Mid~Instantiable, @unchecked Sendable~public~7,1,2,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,95,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,59
	C~~A~Instantiable, @unchecked Sendable~public~10,6,9
	C~~Mid~Instantiable, @unchecked Sendable~public~28,41,57
	C~~B~Instantiable, @unchecked Sendable~public~36,26,9
	C~~Low~Instantiable, @unchecked Sendable~public~7,28,29
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~32,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,53
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~54
	C~~Low~Instantiable, @unchecked Sendable~public~59,1,2,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~95,98,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~87,6,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, gone: Leaf?) {^        self.b = b^        self.gone = gone^    }^^    @Instantiated public let b: B^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~19,7
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~14,1,2,3,50,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,95
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~99,74
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19
	C~~Mid~Instantiable, @unchecked Sendable~public~52,6,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,23
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,57,59
	C~~A~Instantiable, @unchecked Sendable~public~41,31
	C~~B~Instantiable, @unchecked Sendable~public~26,58
	C~~Low~Instantiable, @unchecked Sendable~public~1,2,57,59
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, leaf: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,24,3,30
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,30
	C~~Mid~Instantiable, @unchecked Sendable~public~7,15
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,24,6
	C~~Mid~Instantiable, @unchecked Sendable~public~14,19,6
	C~~A~Instantiable, @unchecked Sendable~public~51,27
	C~~A~Instantiable, @unchecked Sendable~public~14,67
	C~~B~Instantiable, @unchecked Sendable~public~69,18
	C~~Low~Instantiable, @unchecked Sendable~public~19,36
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,6,36
	C~~Mid~Instantiable, @unchecked Sendable~public~14,15
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, missing: (any MissingP)?, other: (any LeafP)?) {^        self.bLazy = bLazy^        self.missing = missing^        self.other = other^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self, onlyIfAvailable: true) public let other: (any LeafP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~76,36
	C~~A~Instantiable, @unchecked Sendable~public~16,23,38
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,41,57,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,58
	C~~B~Instantiable, @unchecked Sendable~public~26,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,19,24
	C~~A~Instantiable, @unchecked Sendable~public~7,67
	C~~B~Instantiable, @unchecked Sendable~public~20,6,33
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,29
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~44,32,26,9
	C~~A~Instantiable, @unchecked Sendable~public~32,33
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,29,7
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,49,57
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<Leaf>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>, missing: (any MissingP)?, gone: Leaf?) {^        self.cBuilder = cBuilder^        self.missing = missing^        self.gone = gone^    }^^    @Received public let cBuilder: Instantiator<C>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,9,14
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~32,31
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,6
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,57,4
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,6,59,4
	C~~Low~Instantiable, @unchecked Sendable~public~28,14
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,49,7
	C~~B~Instantiable, @unchecked Sendable~public~69,85
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,19,24,57,6
	C~~Low~Instantiable, @unchecked Sendable~public~59,1,2,30
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28,41
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~79,62
	C~~B~Instantiable, @unchecked Sendable~public~62,79
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,53,50
	C~~A~Instantiable, @unchecked Sendable~public~24,61
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,59,4
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,44,4
	C~~A~Instantiable, @unchecked Sendable~public~51,9,44
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,36,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, reader: Reader, leaf: SendableLazilyInstantiated<Leaf>) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~36,15,41,66,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~36,42
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~80,39
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~37
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,51,23,38,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,24,57,7
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,20,7
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,67,11
	C~~Mid~Instantiable, @unchecked Sendable~public~7,28
	C~~A~Instantiable, @unchecked Sendable~public~7,51,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,30
	C~~B~Instantiable, @unchecked Sendable~public~8,9,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,19,24,49,4
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~59,47,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,24,50,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~76,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,23,38,9,31
	C~~Low~Instantiable, @unchecked Sendable~public~15,57,31,4
	C~~A~Instantiable, @unchecked Sendable~public~51,6,58
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~26,86
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,50,14
	C~~Low~Instantiable, @unchecked Sendable~public~73,29,36
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28,6,4
	C~~A~Instantiable, @unchecked Sendable~public~36,26,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~87,2,31
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, count: Int, leaf: Leaf) {^        self.anyBBuilder = anyBBuilder^        self.count = count^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Forwarded public let count: Int^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~59,24,6
	C~~Mid~Instantiable, @unchecked Sendable~public~36,28,29,6
	C~~A~Instantiable, @unchecked Sendable~public~36,32,26
	C~~B~Instantiable, @unchecked Sendable~public~26,32,56
	C~~A~Instantiable, @unchecked Sendable~public~47,23,56
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,5,70
	C~~C~Instantiable, @unchecked Sendable~public~78
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,77,2,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,9,14
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,30,14
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~76
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23,38
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~94
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~44,19
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,20,9
	C~~Low~Instantiable, @unchecked Sendable~public~1,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,16,6
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, leaf: LazilyInstantiated<Leaf>) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,7
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,6,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~37
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,1
	C~~A~Instantiable, @unchecked Sendable~public~51,6,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~15,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,70,59
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~64,91
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,26,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,20,23,38,14
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,2,49
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~69,9,14
	C~~Low~Instantiable, @unchecked Sendable~public~31,28
	C~~A~Instantiable, @unchecked Sendable~public~44,67,20,9
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~17,74
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~77,2,6,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,78,70,48
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~78,5
	C~~Low~Instantiable, @unchecked Sendable~public~19,59,4
	C~~A~Instantiable, @unchecked Sendable~public~16,68
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,1,2,6
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, gone: Leaf?) {^        self.anyABuilder = anyABuilder^        self.gone = gone^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~63,62
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~62,63
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,29,14
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,44
	C~~B~Instantiable, @unchecked Sendable~public~8,48
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,31
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,14,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,20,9
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,67
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,95,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,17
	C~~B~Instantiable, @unchecked Sendable~public~44,17,42,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,6
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~73,44
	C~~A~Instantiable, @unchecked Sendable~public~51,6,70,44
	C~~B~Instantiable, @unchecked Sendable~public~25,88
	C~~A~Instantiable, @unchecked Sendable~public~16,59
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,57
	C~~Low~Instantiable, @unchecked Sendable~public~59,19,24,50
	C~~A~Instantiable, @unchecked Sendable~public~67,20,9
	C~~B~Instantiable, @unchecked Sendable~public~20,67,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~31,15,41
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,42,6,23
	C~~Low~Instantiable, @unchecked Sendable~public~1,6
	C~~Mid~Instantiable, @unchecked Sendable~public~59,15,41
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: SendableInstantiator<B>, onDone: @escaping @Sendable () -> Void) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.onDone = onDone^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,15
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, b: B, missing: (any MissingP)?, count: Int) {^        self.leaf = leaf^        self.b = b^        self.missing = missing^        self.count = count^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Forwarded public let count: Int^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,6
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<Leaf>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>, gone: Leaf?) {^        self.cBuilder = cBuilder^        self.gone = gone^    }^^    @Received public let cBuilder: Instantiator<C>^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~7,1,2,3,57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~8,85
	C~~A~Instantiable, @unchecked Sendable~public~5,93,23
	C~~B~Instantiable, @unchecked Sendable~public~93,5,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~87,2,6,7
	C~~Low~Instantiable, @unchecked Sendable~public~28,57,6,4
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,30,59
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~32,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,28,29
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~59,32
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~79,64
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~64,79
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19,4
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~36,20,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~28,57,6
	C~~Mid~Instantiable, @unchecked Sendable~public~7,1,2,3,30
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader) {^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Received public let anyCBuilder: ErasedInstantiator<(), AnyC>^^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,19,24,49,50
	C~~A~Instantiable, @unchecked Sendable~public~67,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: Leaf^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~~A~Instantiable, @unchecked Sendable~public~24,59
	C~~A~Instantiable, @unchecked Sendable~public~42,6,23,38,61
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,29,66,57,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,28,30
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,51,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,67,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~51,6
	C~~Low~Instantiable, @unchecked Sendable~public~19,50,36
	C~~A~Instantiable, @unchecked Sendable~public~51,9,36
	C~~B~Instantiable, @unchecked Sendable~public~20,6,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,30,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,9,31
	C~~B~Instantiable, @unchecked Sendable~public~25,9,59
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,30
	C~~A~Instantiable, @unchecked Sendable~public~5,10,6
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~14,28,57
	C~~A~Instantiable, @unchecked Sendable~public~26,33
	C~~Mid~Instantiable, @unchecked Sendable~public~77,36
	C~~A~Instantiable, @unchecked Sendable~public~24,70
	C~~B~Instantiable, @unchecked Sendable~public~78,9
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~31,19
	C~~A~Instantiable, @unchecked Sendable~public~31,51,23
	C~~Low~Instantiable, @unchecked Sendable~public~1,2,30,4
	C~~A~Instantiable, @unchecked Sendable~public~5,9,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,6
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~36,54,9
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~31,19
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,16
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,6,58
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,50
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,14
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~26,27
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,57,6,31
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>) {^        self.bLazy = bLazy^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^}
	C~~Low~Instantiable, @unchecked Sendable~public~15,57
	C~~A~Instantiable, @unchecked Sendable~public~31,51,6,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~31,19,6
	C~~A~Instantiable, @unchecked Sendable~public~51,23,58
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~10
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, onDone: @escaping @Sendable () -> Void) {^        self.bBuilder = bBuilder^        self.onDone = onDone^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	C~~Low~Instantiable, @unchecked Sendable~public~28,30
	C~~A~Instantiable, @unchecked Sendable~public~59,26,9
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~87
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>, count: Int) {^        self.anyABuilder = anyABuilder^        self.count = count^    }^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^^    @Forwarded public let count: Int^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~7,19
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,51
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,21
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,57,14,4
	C~~B~Instantiable, @unchecked Sendable~public~25,86
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,50
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,24
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~10,33
	C~~Mid~Instantiable, @unchecked Sendable~public~31,19,50
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19,24,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,23,38
	C~~A~Instantiable, @unchecked Sendable~public~47
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, onDone: @escaping @Sendable () -> Void) {^        self.bBuilder = bBuilder^        self.onDone = onDone^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>, missing: (any MissingP)?) {^        self.cBuilder = cBuilder^        self.missing = missing^    }^^    @Received public let cBuilder: Instantiator<C>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~73
	C~~B~Instantiable, @unchecked Sendable~public~25,6,56
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, missing: (any MissingP)?, reader: Reader, leaf: SendableLazilyInstantiated<Leaf>) {^        self.b = b^        self.missing = missing^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,14
	C~~Low~Instantiable, @unchecked Sendable~public~14,52
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, count: Int) {^        self.bLazy = bLazy^        self.count = count^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Forwarded public let count: Int^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<Int, AnyA>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<Int, AnyA>^^    @Instantiated public let reader: Reader^}
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, onDone: @escaping @Sendable () -> Void) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.onDone = onDone^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,76
	C~~A~Instantiable, @unchecked Sendable~public~75,23,38,60
	C~~Mid~Instantiable, @unchecked Sendable~public~31,1,30
	C~~A~Instantiable, @unchecked Sendable~public~31,51,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~14,15,41,66
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~79,86
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~82,6
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~59,1,2,50,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,5,10,6,9
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,6
	C~~A~Instantiable, @unchecked Sendable~public~45,47,70
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,31,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,31
	C~~B~Instantiable, @unchecked Sendable~public~20,71
	C~~Low~Instantiable, @unchecked Sendable~public~28,30,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~22,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,90
	C~~Mid~Instantiable, @unchecked Sendable~public~73,6
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,4
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, missing: (any MissingP)?, reader: Reader) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,59
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~41,68
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,30
	C~~B~Instantiable, @unchecked Sendable~public~44,26,9
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~44,87,2
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,93,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~93,5,65
	C~~A~Instantiable, @unchecked Sendable~public~17,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,5,10
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,29
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32
	C~~A~Instantiable, @unchecked Sendable~public~17,6,70,33
	C~~A~Instantiable, @unchecked Sendable~public~67,20,70,9,59
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,57,31
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,6
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,6
	C~~A~Instantiable, @unchecked Sendable~public~63
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~31,19,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,23,71
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,23,36
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~55,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~52
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,28,50
	C~~B~Instantiable, @unchecked Sendable~public~26,90
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~22,14
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~26,27
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,29,57
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~20,6
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,66
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, bBuilder: SendableInstantiator<B>?, onDone: @escaping @Sendable () -> Void) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.onDone = onDone^    }^^    @Instantiated public let leaf: any LeafP^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Forwarded public let onDone: @Sendable () -> Void^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>?, missing: (any MissingP)?, reader: Reader) {^        self.cBuilder = cBuilder^        self.missing = missing^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let cBuilder: SendableInstantiator<C>?^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~24,9,14
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,15,50
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, reader: Reader) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: B^^    @Instantiated public let reader: Reader^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^    }^^    @Received public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,30,59
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~24,6,9,59
	C~~Mid~Instantiable, @unchecked Sendable~public~59,19,24,49
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~59,67,70
	C~~B~Instantiable, @unchecked Sendable~public~69,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,50
	C~~A~Instantiable, @unchecked Sendable~public~14,42,17,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,10,9
	C~~Mid~Instantiable, @unchecked Sendable~public~36,1,2
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, gone: Leaf?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.gone = gone^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~~A~Instantiable, @unchecked Sendable~public~7,32,70,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,73,29
	C~~A~Instantiable, @unchecked Sendable~public~59,42,23,38
	C~~B~Instantiable, @unchecked Sendable~public~17,61
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,57
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,1
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, bLazy: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.bLazy = bLazy^    }^^    @Instantiated public let leaf: any LeafP^^    @Instantiated public let bLazy: LazilyInstantiated<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, missing: (any MissingP)?, leaf: any LeafP) {^        self.c = c^        self.missing = missing^        self.leaf = leaf^    }^^    @Instantiated public let c: C^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Received public let leaf: any LeafP^}
	C~~B~Instantiable, @unchecked Sendable~public~59,25,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~28,29
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, missing: (any MissingP)?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~A~Instantiable, @unchecked Sendable~public~63,23,38
	C~~B~Instantiable, @unchecked Sendable~public~101
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~76,29,53,4
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19,57,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,9,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,1
	C~~A~Instantiable, @unchecked Sendable~public~42,17,23,38
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,57
	C~~A~Instantiable, @unchecked Sendable~public~31,32,26,6,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,57
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, missing: (any MissingP)?) {^        self.anyBBuilder = anyBBuilder^        self.missing = missing^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,57
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~59,28,29,57
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~32,26
	C~~B~Instantiable, @unchecked Sendable~public~44,54,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,53,50
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,29,66,50,14
	C~~A~Instantiable, @unchecked Sendable~public~63,14
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19,24,59
	C~~A~Instantiable, @unchecked Sendable~public~45,47,23,38
	C~~A~Instantiable, @unchecked Sendable~public~67,70,9
	C~~Mid~Instantiable, @unchecked Sendable~public~14,28,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,51
	C~~Mid~Instantiable, @unchecked Sendable~public~77,31
	C~~A~Instantiable, @unchecked Sendable~public~51,70
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,36,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,36
	C~~B~Instantiable, @unchecked Sendable~public~64,6,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,57,44
	C~~B~Instantiable, @unchecked Sendable~public~10,97
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,36
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,50,6
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^}
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,41,66,57
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~80,9,44
	C~~Mid~Instantiable, @unchecked Sendable~public~36,73,29
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~36,32,70
	C~~B~Instantiable, @unchecked Sendable~public~84,39
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: Leaf) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Instantiated public let leaf: Leaf^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~20,48
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,50,14
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^}
	C~~Low~Instantiable, @unchecked Sendable~public~1,57,44
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~28,50,4
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,49,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,6,23,59
	C~~B~Instantiable, @unchecked Sendable~public~69,68
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,30,6,14
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~5,14
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,30,31
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~95,98,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~44,19,2
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,5
	C~~Low~Instantiable, @unchecked Sendable~public~1,6,7,4
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,87,2,3,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~59,5,23
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~87,6
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, count: Int, leaf: Instantiator<Leaf>) {^        self.b = b^        self.count = count^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Forwarded public let count: Int^^    @Instantiated public let leaf: Instantiator<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>?, leaf: Instantiator<Leaf>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<Int, AnyA>?^^    @Received public let leaf: Instantiator<Leaf>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~36,1,2,30
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~19,24,49,57,6
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: SendableLazilyInstantiated<Leaf>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: Instantiator<C>, leaf: SendableLazilyInstantiated<Leaf>?) {^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Received public let cBuilder: Instantiator<C>^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^}
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~19,2,49,57,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,14
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~69,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,24,57,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,6,9,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,15,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~7,51,23
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~14,28,41,4
	C~~A~Instantiable, @unchecked Sendable~public~42,27
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2,3
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,36
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8,6,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,15
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~59,22
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, count: Int, gone: Leaf?) {^        self.aBuilder = aBuilder^        self.count = count^        self.gone = gone^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Forwarded public let count: Int^^    @Received(onlyIfAvailable: true) public let gone: Leaf?^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,44
	C~~Low~Instantiable, @unchecked Sendable~public~44,28,29
	C~~A~Instantiable, @unchecked Sendable~public~44,32,6,9
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,2,3,57,14
	C~~A~Instantiable, @unchecked Sendable~public~5,14
	C~~B~Instantiable, @unchecked Sendable~public~8,6,9
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~59,26,9
	C~~Mid~Instantiable, @unchecked Sendable~public~7,28,50,6
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,4
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~25,56
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,57,36
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,6,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~45,9,14
	C~~B~Instantiable, @unchecked Sendable~public~47
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28
	C~~A~Instantiable, @unchecked Sendable~public~24,6
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~26
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,2,57
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~44,5,20
	C~~B~Instantiable, @unchecked Sendable~public~20,5,9
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,50
	C~~Mid~Instantiable, @unchecked Sendable~public~52,29,53
	C~~A~Instantiable, @unchecked Sendable~public~32,23
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,50
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,31
	C~~A~Instantiable, @unchecked Sendable~public~42,17,23,38,31
	C~~B~Instantiable, @unchecked Sendable~public~17,42,6,9
	C~~Low~Instantiable, @unchecked Sendable~public~15,41,66,50
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,24
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~98,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,75,6,23,38
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,1,4
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, onDone: @escaping @Sendable () -> Void) {^        self.bBuilder = bBuilder^        self.onDone = onDone^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^^    @Forwarded public let onDone: @Sendable () -> Void^}
	C~~Low~Instantiable, @unchecked Sendable~public~59,15,41,66,6
	C~~Mid~Instantiable, @unchecked Sendable~public~31,15,57
	C~~B~Instantiable, @unchecked Sendable~public~17,58
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,30,6
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~5,10
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,5
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~59,15,41,6,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,79
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, missing: (any MissingP)?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.missing = missing^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,2,3,57,14
	C~~A~Instantiable, @unchecked Sendable~public~5,6,9
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,24,50
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,67,9
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~88
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~22,44
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15
	C~~Mid~Instantiable, @unchecked Sendable~public~15,29,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,17
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~59,19,24,50,4
	C~generateDependencyTree: true, generateMock: .public~Low~Instantiable, @unchecked Sendable~public~36,15,41
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, count: Int, name: String) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.count = count^        self.name = name^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, reader: Reader) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28,59
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,59
	C~~A~Instantiable, @unchecked Sendable~public~98,9,14
	C~~B~Instantiable, @unchecked Sendable~public~17,74
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,66,50,59
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,59
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~28,57,44
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,33
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,57,14
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: any LeafP) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: any LeafP) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let leaf: any LeafP^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~98
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~1,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,10,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~7,42,70,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,44
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~73,29,6
	C~~A~Instantiable, @unchecked Sendable~public~32,84,70
	C~~B~Instantiable, @unchecked Sendable~public~84,32
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,2,50,4
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~36,15,57,6
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, leaf: SendableLazilyInstantiated<Leaf>) {^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let c: C^^    @Received public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,53,57,31
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~101,9
	C~~Mid~Instantiable, @unchecked Sendable~public~28,14
	C~~A~Instantiable, @unchecked Sendable~public~41,27
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,59
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~1,2,30
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~36,15,41,66
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,42,23
	C~~B~Instantiable, @unchecked Sendable~public~80,6,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~52,29,14
	C~~B~Instantiable, @unchecked Sendable~public~55,27
	C~~Low~Instantiable, @unchecked Sendable~public~1,2,3,6
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,14
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,57,36
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: SendableLazilyInstantiated<Leaf>) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^^    @Received public let leaf: SendableLazilyInstantiated<Leaf>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~28,57,36
	C~~A~Instantiable, @unchecked Sendable~public~51,36
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~42,9,31
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,41,50,31
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~14,28,30
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~7,1,2,6
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~10,85
	C~~A~Instantiable, @unchecked Sendable~public~67,20,6
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,57,6,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,97
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,31
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,30
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~42,31
	C~~Mid~Instantiable, @unchecked Sendable~public~15,41,44
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>?, aBuilder: SendableInstantiator<A>?, count: Int, name: String) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.count = count^        self.name = name^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?, bBuilder: SendableInstantiator<B>?, reader: Reader) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,6,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,26,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~73
	C~~B~Instantiable, @unchecked Sendable~public~69,6,86
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~14,1,2,6
	R~@Instantiable(generateDependencyTree: true, generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: any LeafP^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~31,87,2
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<Int, AnyA>, count: Int, other: Leaf?) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.count = count^        self.other = other^    }^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^^    @Forwarded public let count: Int^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf).self, onlyIfAvailable: true) public let other: Leaf?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Int, AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<Int, AnyA>^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~~Low~Instantiable, @unchecked Sendable~public~77,2,6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,5,70,9
	C~~B~Instantiable, @unchecked Sendable~public~78
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,57,31
	C~~A~Instantiable, @unchecked Sendable~public~42,6,23
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,10,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,1,57,4
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,42,9,36
	C~~Mid~Instantiable, @unchecked Sendable~public~28,29,53,50,4
	C~~A~Instantiable, @unchecked Sendable~public~32,9,36
	C~~B~Instantiable, @unchecked Sendable~public~82,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~59,15,41,66
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,41
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, reader: Reader) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated public let reader: Reader^}
	C~~Mid~Instantiable, @unchecked Sendable~public~44,87,2,3
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,23,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~95,23
	C~~B~Instantiable, @unchecked Sendable~public~44,99,9
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,23
	C~~B~Instantiable, @unchecked Sendable~public~55,9,31
	C~~Mid~Instantiable, @unchecked Sendable~public~87,2,6,4
	C~~A~Instantiable, @unchecked Sendable~public~31,5,23,9
	C~~Mid~Instantiable, @unchecked Sendable~public~15,30,4
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~87,44
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51,23,44
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~1,2,3
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~45,47,23,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,50
	C~~B~Instantiable, @unchecked Sendable~public~17,9,44
	C~~Mid~Instantiable, @unchecked Sendable~public~31,19,24
	C~~A~Instantiable, @unchecked Sendable~public~31,67,6
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,14
	C~~A~Instantiable, @unchecked Sendable~public~51,6,14
	C~~A~Instantiable, @unchecked Sendable~public~24,6,14
	C~~B~Instantiable, @unchecked Sendable~public~80,9,7
	C~~Mid~Instantiable, @unchecked Sendable~public~1,24
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~67,44
	C~~Low~Instantiable, @unchecked Sendable~public~19,14
	C~~B~Instantiable, @unchecked Sendable~public~20,18
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~7,63,62,9
	C~~B~Instantiable, @unchecked Sendable~public~59,26,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~14,1,2,4
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, anyBBuilder: ErasedInstantiator<(), AnyB>?) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: any LeafP^^    @Received(onlyIfAvailable: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>?^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>?, reader: Reader) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received(onlyIfAvailable: true) public let anyABuilder: ErasedInstantiator<(), AnyA>?^^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19,2
	C~~A~Instantiable, @unchecked Sendable~public~7,5,20,70,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~7,1,2,3,6
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~19,24,49,6,4
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,41,30
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~59,1,50
	C~~A~Instantiable, @unchecked Sendable~public~59,98,9
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~28,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~41,14
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~44,25,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,14
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>?, reader: Reader, leaf: any LeafP) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>?) {^        self.cBuilder = cBuilder^    }^^    @Received(onlyIfAvailable: true) public let cBuilder: SendableInstantiator<C>?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~31,28,57
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~14,52,29,53
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~14,32,6,23
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~54,9
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~55
	C~generateDependencyTree: true, generateMock: true~Low~Instantiable, @unchecked Sendable~public~1,30
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^    }^^    @Received public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~31,15,30,6
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~15
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,51,6,23,38
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~15,41,66,50
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, missing: (any MissingP)?, reader: Reader, leaf: Leaf?) {^        self.bBuilder = bBuilder^        self.missing = missing^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^^    @Instantiated public let reader: Reader^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~52
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, missing: (any MissingP)?) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^        self.missing = missing^    }^^    @Received public let bBuilder: SendableInstantiator<B>^^    @Received public let aBuilder: SendableInstantiator<A>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~14,1,2,3
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, anyBBuilder: ErasedInstantiator<(), AnyB>, missing: (any MissingP)?) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.missing = missing^    }^^    @Instantiated public let leaf: any LeafP^^    @Received public let anyBBuilder: ErasedInstantiator<(), AnyB>^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~7,19,24
	C~~A~Instantiable, @unchecked Sendable~public~7,67,20
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~14,15,41
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, bBuilder: SendableInstantiator<B>?, count: Int, name: String) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.count = count^        self.name = name^    }^^    @Instantiated public let leaf: any LeafP^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Forwarded public let count: Int^^    @Forwarded public let name: String^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?, leaf: (any LeafP)?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^}
	C~~A~Instantiable, @unchecked Sendable~public~51,6,70
	C~~B~Instantiable, @unchecked Sendable~public~14,17,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~51,61
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,59
	C~~Mid~Instantiable, @unchecked Sendable~public~73,29
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,70,9,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,9
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>?, reader: Reader, leaf: any LeafP) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: any LeafP^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>?) {^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?^}
	C~~Low~Instantiable, @unchecked Sendable~public~31,19,24
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~31,45,9
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,24,59
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~47,45,9
	C~generateDependencyTree: true, generateMock: true~A~Instantiable, @unchecked Sendable~public~51,7
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~26,85
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,30
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,24,57,6
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~14,67,10
	C~~B~Instantiable, @unchecked Sendable~public~10,67,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~44,28,6,4
	C~~B~Instantiable, @unchecked Sendable~public~26,9,44
	C~~Mid~Instantiable, @unchecked Sendable~public~36,1,2,50
	C~~A~Instantiable, @unchecked Sendable~public~5,10,56
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,66
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~80,6,61
	C~~A~Instantiable, @unchecked Sendable~public~16,6,9,36
	C~~B~Instantiable, @unchecked Sendable~public~17,86
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,24,50,6
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>?) {^        self.bBuilder = bBuilder^    }^^    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>?) {^        self.aBuilder = aBuilder^    }^^    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~31,15
	C~~A~Instantiable, @unchecked Sendable~public~17,6,71
	C~generateDependencyTree: true, generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~31,25,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,24
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,39
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~14,19,24,6,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~14,67,20
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~20,67,9
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: any LeafP, bLazy: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.bLazy = bLazy^    }^^    @Instantiated public let leaf: any LeafP^^    @Instantiated public let bLazy: LazilyInstantiated<B>^}
	R~@Instantiable^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, reader: Reader) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~15,41,66,30,31,4
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~79,90
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~82
	C~~B~Instantiable, @unchecked Sendable~public~25,58
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~28,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~17,9,36
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,30,36
	C~~Mid~Instantiable, @unchecked Sendable~public~76,31
	C~~A~Instantiable, @unchecked Sendable~public~41,23,38,31
	C~~Mid~Instantiable, @unchecked Sendable~public~28,30,6,4
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~15,41,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,6
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,30,6
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bLazy: LazilyInstantiated<B>, leaf: Leaf) {^        self.bLazy = bLazy^        self.leaf = leaf^    }^^    @Instantiated public let bLazy: LazilyInstantiated<B>^^    @Instantiated public let leaf: Leaf^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(c: C, other: Leaf) {^        self.c = c^        self.other = other^    }^^    @Instantiated public let c: C^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) public let other: Leaf^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29,57,7
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~16,6,36
	C~~Mid~Instantiable, @unchecked Sendable~public~31,1,57
	C~~Mid~Instantiable, @unchecked Sendable~public~15,4
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,50
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~26,32,6
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~14,1,57
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,18
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,28,29,57
	R~@Instantiable^public struct A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Instantiated public let reader: Reader^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,19,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~67,9
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~31,15,41
	C~~A~Instantiable, @unchecked Sendable~public~79,64,23,9
	C~~B~Instantiable, @unchecked Sendable~public~64,79
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~19,24,57
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.bBuilder = bBuilder^        self.aBuilder = aBuilder^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Received public let aBuilder: Instantiator<A>^}
	R~@Instantiable(generateMock: .public)^public struct B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Received public let aBuilder: Instantiator<A>^^    @Received public let bBuilder: Instantiator<B>^}
	C~generateDependencyTree: true, generateMock: true~Mid~Instantiable, @unchecked Sendable~public~28,29,14
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,26,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~26,32
	C~generateMock: true~Mid~Instantiable, @unchecked Sendable~public~76,6,4
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~51,23,38,31
	C~generateMock: true~C~Instantiable, @unchecked Sendable~public~75
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,1,2
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~95,98,6,91
	C~~B~Instantiable, @unchecked Sendable~public~44,25,9
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~59,28,29,50
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	R~@Instantiable(generateMock: true)^public struct B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, other: Leaf?) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.other = other^    }^^    @Received public let anyABuilder: SendableErasedInstantiator<(), AnyA>^^    @Received public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (Leaf?).self, onlyIfAvailable: true) public let other: Leaf?^}
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,2,3,31,4
	C~generateDependencyTree: true, generateMock: .public~A~Instantiable, @unchecked Sendable~public~5,9
	C~~Low~Instantiable, @unchecked Sendable~public~52,29,53,7,4
	C~~A~Instantiable, @unchecked Sendable~public~32,6,23,9,7
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~59,15,41
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~17,33
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~28,29,53,50
	C~isRoot: true, generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2,3,6,44
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~5,44
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~8,88
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,29,36
	C~~A~Instantiable, @unchecked Sendable~public~32,26,6,36
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~36,77,2
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~36,5,78,6,70,9
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~15,50,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~42,44
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,41,44
	C~~A~Instantiable, @unchecked Sendable~public~42,17,70
	C~~Low~Instantiable, @unchecked Sendable~public~28,29,53,50
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~28,4
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~24,6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24,23,38,14
	C~~B~Instantiable, @unchecked Sendable~public~25,18
	C~generateDependencyTree: true~Low~Instantiable, @unchecked Sendable~public~36,19,6
	C~~B~Instantiable, @unchecked Sendable~public~20,43
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~25,86
	C~isRoot: true, generateMock: .public~Root~Instantiable, @unchecked Sendable~public~14,28,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~24,6,70,9,36
	C~~B~Instantiable, @unchecked Sendable~public~25,9,44
	C~~A~Instantiable, @unchecked Sendable~public~44,67,20
	C~~B~Instantiable, @unchecked Sendable~public~20,67,6,9
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,2
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~15,41,50
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~36,79,64
	C~~B~Instantiable, @unchecked Sendable~public~64,79,6,33
	C~generateMock: .public~Low~Instantiable, @unchecked Sendable~public~19,6
	C~generateMock: true~Low~Instantiable, @unchecked Sendable~public~1,2,50
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~59,95,98,9
	C~generateMock: true~B~Instantiable, @unchecked Sendable~public~98,95
	C~~Low~Instantiable, @unchecked Sendable~public~19,24,57
	R~@Instantiable(generateMock: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, reader: Reader, leaf: LazilyInstantiated<Leaf>) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received public let bBuilder: Instantiator<B>^^    @Instantiated public let reader: Reader^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,30,31
	C~~B~Instantiable, @unchecked Sendable~public~36,17,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~16,9,59
	R~@Instantiable(generateMock: .public)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B) {^        self.b = b^    }^^    @Instantiated public let b: B^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~28,29
	C~~A~Instantiable, @unchecked Sendable~public~32,26,9,36
	C~~A~Instantiable, @unchecked Sendable~public~20,70,21
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~7,19,4
	R~@Instantiable(generateDependencyTree: true)^public struct A: Instantiable, @unchecked Sendable {^    public init(b: B, missing: (any MissingP)?) {^        self.b = b^        self.missing = missing^    }^^    @Instantiated public let b: B^^    @Instantiated(onlyIfAvailable: true) public let missing: (any MissingP)?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~37
	"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first 250 hold every pair of values each of the matrix's kits gives its apps; the rest follow in the set's order. A
	/// new app goes at the end, so that the seeds of the others stay.
	static let list = """
	0 1 2 3 4 5 6 7 8 9 10 11 12 13
	0 14 15 16 17 18 19 13
	0 20 21 6 8 9
	22 23 24 8 9 25 26
	22 14 27 28 29 30 31 10 25 32
	0 33 34 35 6 36 11
	0 37 38 39 40 41 6 10 13
	22 42 43 44 6 13 25 45 38
	46 47 48 49 50 51 52 53 54 13
	22 55 56 57 6 58 13 25 1
	0 59 38 60 61 62 63 6 64 10 11 12
	0 65 66 67 68 6 36 8 9 13
	0 1 69 70 71 10 11 13
	0 72 73 74 75 76 77 10 12 13
	0 78 79 80 6 11
	22 81 82 83 6 84 13 25 85
	0 86 38 87 88 89 6 90 8 9 13
	0 86 38 91 92 93 6 36 8 9 10
	22 94 95 77 96 25 97
	22 98 99 10 25 100
	22 6 25 101 102 103 104 10 11 13
	0 105 106 107 108 109 110 111 112 10
	0 113 114 115 116 47 117 118 119 11
	0 120 121 122 6 8 9 11
	22 123 124 125 29 6 126 10 11 12 25 127
	0 128 129 130 131 6 64 8 9 13
	0 132 106 133 134 135 77 136 13
	22 137 138 139 6 140 11 13 25 45 38
	46 14 30 48 141 142 10 53 143 13
	22 47 144 25 113 145 146 147
	0 14 148 149 150 151 152 30 8 9
	46 6 48 153 154 155 10 13 53 156
	0 45 38 157 158 159 6 36 10 13
	22 6 90 25 37 160 161 162
	22 6 64 25 163 164 165 29 10
	22 14 166 167 30 10 25 168
	0 37 169 170 171 6 10 13
	0 172 173 174 6 7 10 11 13
	0 14 175 176 177 18 178
	46 6 48 179 180 181 36 10 13 53 182
	0 183 184 24 6 90 11
	0 185 186 165 5 10 13
	22 6 36 25 148 187 188 189 8 9 10 11 13
	46 6 48 190 191 192 8 9 10 53 193
	0 14 194 195 196 197 30 198 8 9 11 13
	0 14 37 38 199 200 201 30 202 10
	0 203 204 205 206 6 36 8 9 11
	46 6 48 207 208 209 8 9 53 26
	22 210 211 212 152 6 36 8 9 11 25 213
	0 214 215 216 217 47 218 10 11 12 13
	0 113 219 220 221 222 47 118 119 13
	22 223 224 225 77 226 111 112 10 25 227
	0 45 38 228 229 165 197 6 7 8 9 13
	46 6 48 230 231 63 36 10 13 53 232
	0 233 234 77 235 10
	0 14 236 237 238 30 10 11
	0 127 38 239 240 241 6 10
	0 37 242 243 6 36 10 13
	22 244 245 152 6 246 25 247
	0 113 248 249 147 47 250 13
	0 14 251 252 253 30 254 8 9
	22 6 25 255 256 257 29 10 13
	0 14 101 258 259 28 197 30 31 13
	22 14 30 25 37 260 261 262 5 10 12
	0 148 263 264 165 152 8 9 13
	22 265 266 267 6 10 11 25 100
	46 6 48 268 269 131 36 53 270
	22 271 272 273 5 8 9 10 12 13 25 37
	22 274 275 276 6 36 10 11 25 37
	22 6 25 277 278 279 10 13
	22 14 280 281 282 30 36 13 25 37 38
	22 283 284 285 47 286 10 25 287
	22 288 289 269 290 6 291 8 9 10 25 292 38
	0 14 72 293 294 295 296 111 112
	0 297 298 24 6 299 13
	0 45 300 301 165 63 6 10
	22 302 303 304 206 8 9 25 127 38
	22 305 306 231 5 10 13 25 100
	0 14 65 149 244 307 152 30 198 8 9
	0 37 308 309 310 6 58 8 9
	0 37 38 311 312 313 6 8 9 13
	0 37 38 314 275 245 152 6 315 8 9 11
	0 86 316 317 318 8 9 10 11 13
	0 72 319 320 321 322 77 323 13
	0 100 324 325 326 6 327 8 9 10
	0 328 329 212 152 6 330
	46 6 48 331 44 315 13 53 332
	22 14 333 334 335 336 18 13 25 337
	46 6 48 338 339 340 8 9 53 341
	0 127 342 343 344 345 6 140 11
	46 6 48 346 347 152 246 53 348 13
	0 337 349 350 284 351 10
	0 100 352 124 353 6 10 11 13
	22 354 355 47 118 119 25 356
	0 14 1 357 358 359 30 8 9 13
	22 6 360 25 361 362 363 10 13
	46 14 30 48 364 365 53 366 13
	22 367 368 369 370 10 11 12 13 25 132
	0 371 372 373 374 47 375 118 119 13
	22 14 376 377 24 30 31 25 37
	0 105 378 379 109 76 77 380 111 112 10 13
	22 14 30 31 25 86 38 381 382 139 8 9 13
	22 6 64 25 45 38 383 384 385 152 13
	0 386 387 388 5 6 36 10 11 12 13
	22 389 390 391 6 84 25 392
	22 14 295 296 25 227 393 394 395 111 112 10
	22 6 396 25 397 398 399 8 9 10 11 13
	0 14 400 401 402 30 254 8 9 10 13
	22 403 404 6 291 25 100
	0 127 405 406 10 13
	22 407 408 201 10 25 59
	46 14 30 48 409 318 202 10 53 410 13
	0 411 219 412 413 414 415 118 119 13
	22 416 417 165 197 6 36 25 85
	0 14 418 419 414 420 18 421 10
	0 59 422 423 318 6 360 8 9 10
	22 6 396 25 424 425 4 5 10 11 12 13
	22 426 427 6 140 8 9 10 11 13 25 428
	0 72 429 430 431 10 11 13
	0 432 433 434 435 6 8 9 13
	22 436 437 231 438 10 13 25 37
	46 6 48 439 53 440 13
	0 105 106 441 442 443 444 77 111 112
	0 445 27 446 76 77 111 112 10 13
	22 6 58 25 101 447 448 339 8 9 11
	0 449 450 231 451 10 13
	0 14 100 452 453 454 30 254 10 11 13
	22 6 340 25 45 38 455 456 457 13
	22 6 192 25 45 38 458 459 304 206 11
	22 6 25 460 461 462 155 10
	0 463 464 8 9 13
	0 465 466 467 10 13
	0 100 468 469 470 6 10 11 13
	22 471 472 473 197 6 25 37 38
	0 474 475 476 152 6 11
	0 477 478 231 479 6 140 8 9 10 13
	22 14 30 31 25 101 480 481 10 13
	22 482 483 484 6 340 8 9 10 13 25 86 38
	0 14 37 38 485 188 189 30 202 10 11 13
	22 6 84 25 37 38 486 487 488 10
	22 47 489 25 490 491 13
	0 132 106 492 493 494 10 11 13
	22 495 496 47 497 10 13 25 337
	0 37 38 498 108 499 206 6 13
	0 127 500 501 62 502 6 10 12
	0 37 503 504 505 29 6 140 10 12 13
	0 506 507 508 47 10
	22 77 509 25 72 510 511 512 111 112 10 13
	46 77 48 513 514 96 13 53 515
	22 516 517 518 6 519 8 9 10 11 13 25 213 38
	22 520 521 522 152 6 36 25 100
	0 37 38 523 524 525 6 36 10 11 13
	0 132 526 527 528 77 529 111 112 13
	22 77 25 530 531 532 10 11
	46 47 48 533 534 10 53 535
	46 6 48 536 62 29 36 10 11 12 53 537
	22 538 539 540 6 8 9 10 11 25 37
	0 541 542 543 6 126 10
	22 77 509 25 72 544 545 109 546 10 13
	22 547 165 29 6 330 10 13 25 548
	22 6 246 25 86 149 549 550 152 8 9 13
	0 1 551 552 553 13
	0 132 554 555 556 76 77 557 10 13
	0 100 558 559 165 479 6 10 13
	22 560 561 282 6 360 13 25 100
	0 86 38 562 563 564 206 6 8 9 13
	46 6 48 565 566 36 53 567
	22 14 568 569 570 546 295 571 10 11 12 13 25 132
	22 572 186 573 197 6 13 25 127
	22 6 291 25 65 574 575 576 197 8 9 13
	0 132 106 577 578 528 77 579 13
	22 6 7 25 37 38 580 581 522 152
	0 292 38 582 583 6 140 8 9 10
	22 14 30 254 25 85 584 585 4 5 10 11 12
	0 14 213 38 586 587 518 30 254 8 9 10
	0 14 588 589 590 30 31 10 13
	22 551 591 592 6 64 13 25 37
	46 6 48 593 553 140 53 594
	0 595 596 24 6 519 11 13
	46 6 48 597 598 197 53 599
	0 600 601 602 6 192 10 13
	22 6 126 25 37 38 603 604 605 606 10 11 12
	22 14 295 296 25 132 607 325 608 546 10 13
	46 6 48 609 610 53 611
	22 612 613 77 614 13 25 132 106
	22 615 616 617 6 13 25 45
	0 37 618 619 620 479 6 10
	0 127 38 621 622 6 64 8 9 10 13
	0 37 623 624 625 6 36 13
	46 6 48 626 605 627 330 8 9 10 11 12 53 628
	0 629 630 238 6 36 10
	0 14 105 631 632 633 295 111 112 10
	0 59 634 635 636 6 126 11 13
	0 14 637 638 620 479 30 10
	0 639 640 641 77 509 111 112
	0 113 642 643 644 645 47 218 10 13
	22 6 36 25 100 66 646 647
	22 6 84 25 101 648 450 649
	22 6 25 59 650 651 652 10
	22 14 295 25 72 653 654 655 10 13
	0 656 657 658 659 6 246 10
	22 6 140 25 37 38 660 661 662 8 9
	46 6 48 663 664 36 10 13 53 665
	22 666 667 668 47 286 118 119 25 669
	0 100 670 671 6 519 10
	46 14 30 48 672 13 53 673
	22 47 674 25 675 676 677 415 13
	46 6 48 678 318 10 53 679
	22 6 36 25 37 38 680 681 682 13
	46 6 48 683 684 685 53 686
	0 37 687 688 689 10 11 13
	22 6 36 25 690 691 692 13
	0 14 127 693 694 695 30 10 11 13
	22 6 299 25 45 696 697 165 152 8 9
	0 698 699 700 47 286 118 119 11 13
	0 113 219 701 702 703 47 704 118 119 13
	22 705 706 566 6 8 9 25 86 38
	22 707 313 13 25 708
	22 14 709 710 711 295 296 25 72
	22 712 713 714 415 47 13 25 113 219
	0 14 100 258 715 620 197 30
	0 37 38 716 717 564 29 6 8 9 10 13
	0 718 719 720 6 396 11
	0 721 722 165 152 6 8 9 13
	22 6 396 25 37 38 723 724 8 9 10
	0 14 105 725 726 727 295 728 111 112 11
	22 6 25 100 729 730 212 152 13
	22 6 90 25 59 731 732 733
	22 6 291 25 734 735 736 10
	22 737 738 739 47 118 119 10 11 13 25 411
	22 740 741 77 509 10 11 25 742
	22 6 25 59 743 744 10 13
	0 37 745 746 747 6 10 11
	0 45 748 749 750 6 8 9
	0 113 219 751 683 752 13
	0 292 263 753 8 9
	0 37 38 754 755 756 8 9 10 11 13
	0 72 757 758 759 111 112 13
	0 1 436 384 760 6 327 10
	22 6 25 37 761 762 763 764 8 9 10 11 12 13
	0 37 765 640 269 766 6 519
	22 6 25 127 38 767 768 769 181 10 11 12 13
	22 383 770 6 340 13 25 59 38
	22 771 772 773 6 192 10 13 25 127
	22 774 775 668 47 286 13 25 776
	0 777 778 779 6 8 9
	22 6 25 86 780 781 782 152 8 9
	0 37 38 562 783 24 6 519
	0 132 784 785 786 77 787 111 112 10 11
	0 371 788 789 790 415 47 791 118 119 11 13
	22 792 569 793 10 11 13 25 132 106
	0 37 38 794 795 44 8 9 13
	0 1 648 796 620 197 6
	22 797 798 6 8 9 10 11 25 799
	46 6 48 800 801 53 802
	0 803 804 488 6 36 8 9 10 11
	0 805 141 806 336 47 52
	0 59 807 808 809 6 36 10 11
	0 810 27 811 10 13
	22 6 25 812 813 814 206
	22 14 30 36 25 59 648 815 13
	0 101 816 817 174 6 396 10 11
	22 77 226 25 72 818 819 820 10 13
	22 821 822 576 502 6 36 10 25 100
	0 823 824 566 6 360 13
	0 825 826 733 6 7 8 9 13
	0 827 828 139 6 246 8 9
	0 829 830 831 6 10 13
	0 14 37 832 272 833 30 36 13
	0 45 38 834 835 165 627 6 7 8 9 10
	0 836 244 566
	0 37 38 837 838 62 29 6 330 10 11 12 13
	22 6 36 25 839 840 841 8 9 10 11
	0 432 842 843 8 9
	0 708 844 13
	0 845 846 793 10
	0 14 113 847 848 849 420 18 178 118 119 10
	0 850 851 390 391
	0 852 853 854 131 6
	0 37 38 855 856 857 197 13
	0 59 38 858 859 756 10 11 13
	0 14 860 861 862 30 31 10 11
	22 77 557 25 72 863 864 865 546 10 11 12
	22 14 560 866 867 30 13 25 45
	0 14 132 106 868 869 870 871 295
	46 47 48 872 873 286 118 119 10 53 874
	0 875 876 877 47 117 10 11
	22 878 879 880 197 6 519 8 9 25 213 38
	0 14 337 881 882 883 18 421 10 11
	0 132 106 884 885 109 546 77 509 10
	0 886 887 6 64 10
	0 37 888 889 165 5 6 10
	0 890 56 891 152 6 340 13
	22 6 519 25 37 892 893 4 5 10 11 12
	0 14 101 894 895 896 197 30 11
	0 897 898 899
	0 100 900 901 390 391 6 140
	0 902 903 904 685
	0 905 906 907 502 6 10 13
	0 908 909 910 6 64 10
	0 127 911 56 191 8 9 10
	0 912 913 47 218 10
	22 14 295 25 132 106 914 915 916 546 10 11 12 13
	0 100 917 918 576 5 6 64 8 9 10 13
	0 14 919 920 921 30 198 10 11 13
	0 922 923 924 47 10 11 13
	0 925 926 6 126 10
	0 927 928 929 13
	22 14 930 931 18 178 10 25 932
	0 59 933 124 62 29 10 11 12
	22 6 64 25 100 66 934 935
	22 936 937 191 6 396 10 11 25 100
	0 59 745 938 939 6 10 11
	46 6 48 940 904 685 53 941
	0 942 943 6 140 13
	0 944 945 946 197 6
	0 14 100 947 948 24 30 36 13
	22 47 286 25 949 950 414 951 10
	0 952 893 953 5 10 11 12 13
	22 6 36 25 954 955 956 10 11
	0 14 26 957 231 197 30 36 8 9 13
	0 37 38 958 959 62 29 6 36 10 11 12 13
	46 14 30 48 960 553 202 53 708
	22 77 961 25 72 962 963 793 111 112 10
	0 964 965 966 967 6 10
	0 968 969 212 152 6 192 11 13
	0 14 970 971 838 62 29 30 31 8 9 10 11 12
	0 972 973 741 10 11
	0 14 37 974 975 189 30 36 10 11
	0 59 976 977 978 6
	46 14 30 48 979 980 202 10 11 53 981
	0 982 983 984 6
	0 37 985 124 986 29 6 519 10 11 12 13
	0 113 219 987 988 989 990 47 10
	0 991 992 993 420 47 10
	0 994 995 996 997 47 13
	0 998 898 999 6 396
	0 1000 1001 1002 6 13
	0 1003 1004 304 206 8 9
	22 1005 1006 13 25 37
	0 37 38 1007 846 385 29 6 58 10
	0 1008 848 891 5 6 36 10 13
	22 6 25 59 1009 1010 1011 131
	22 6 140 25 1012 1013 576 152
	0 1014 1015 1016 6 11 13
	0 1017 1018 1019 6 36 10 11
	0 86 1020 893 1021 6 8 9 10 11
	22 6 36 25 1022 1023 196 197 8 9 13
	22 1024 1025 4 5 6 360 10 11 12 25 45 38
	0 37 38 1026 1027 935 6 519 13
	0 37 1028 1029 1030 6 84 13
	0 1031 1032 1033 47 118 119
	0 127 38 1034 1035 576 63 6 58 10 13
	22 6 519 25 1036 893 4 5 10 11 12
	0 14 1037 1038 1039 391 30
	0 37 1040 1041 1042 627 6 58 10 11 12
	0 292 1043 1044 473 197 6 8 9
	22 6 327 25 45 1045 1046 1019 10 11
	0 85 1047 1044 165 5 10 13
	0 37 38 1048 1049 318 6 64 10
	0 37 1050 1051 4 1052 6 299 10 11 12
	0 14 1053 795 1054 18 178 13
	0 37 38 516 1055 1056 10 11
	46 6 48 1057 165 29 360 10 53 1058
	0 1059 1060 95 77 136
	0 14 1061 1062 1063 295 13
	0 132 106 1064 1065 109 1066 77 614 111 112
	22 1067 1068 5 6 10 25 1069 13
	0 14 1070 1071 165 197 30
	0 45 38 1072 1073 165 451 6 327 8 9 10 13
	0 113 1074 1075 1076 1077 47
	22 6 327 25 1078 1079 1080 8 9
	22 14 30 36 25 101 263 1081 891 152 13
	0 37 38 1082 1083 1084 152 13
	22 1085 1086 6 10 11 25 954
	0 14 85 1087 1088 984 30 254
	0 37 1089 275 1090 6 246 10 11 13
	22 1091 275 1092 951 10 11 12 25 113
	0 1093 1094 553 6 209
	0 14 1095 1096 1097 659 30 36 10 11 12
	22 1098 1083 80 6 25 100
	22 780 1099 904 685 6 64 25 37
	0 1100 1101 857 197 8 9 13
	0 14 37 38 1102 1103 1104 206 30
	22 47 286 25 113 1105 1106 1107 10 11
	22 14 957 747 30 254 10 25 1108
	22 149 170 212 152 25 100
	0 776 1109 47 1110
	0 1111 569 1112 546 10 11 12
	0 14 1113 1114 1115 967 30 10 11 12
	22 1116 1117 24 6 340 25 1
	0 1118 1119 1120 6 36 10 11
	0 100 1121 207 1122 197 6 192 13
	0 85 1123 1124 953 1052 10 11 12 13
	22 1125 1126 1127 6 10 11 13 25 1
	0 37 1128 1129 566 6 396
	46 6 48 1130 1131 10 53 964
	0 100 771 1132 390 181 10
	0 1133 1134 1135 197 6
	22 14 1136 1137 1138 18 19 10 11 12 25 1139
	0 14 1140 1141 576 1142 30 36 10 13
	46 6 48 1143 64 53 1144
	46 6 48 1083 1145 152 53 1146 13
	0 59 1147 1148 566 6
	0 14 1149 1150 165 479 30 36 10
	0 1151 1152 1153 6 10 11
	22 569 1154 546 10 11 12 13 25 1155
	22 1156 44 6 140 13 25 1157
	0 45 38 1158 893 363 6 36 10 11
	0 1159 1160 1161 77 111 112
	22 1162 1163 191 6 192 10 11 25 100
	22 6 7 25 127 1164 1165 318 8 9 10 11
	0 72 1166 1167 1168 1066 77
	0 14 100 1169 1170 522 152 30 198 8 9
	46 6 48 1171 24 36 53 1172
	0 1173 1174 8 9 10
	22 1010 1175 967 10 13 25 1176
	0 14 1177 846 1178 76 295 571 111 112 10
	0 1179 56 576 1142 6 84 8 9 10 13
	0 1180 848 17 13
	0 127 1181 186 1182 6
	0 86 1183 179 1184 8 9 10 13
	22 6 36 25 59 38 1185 1186 692
	0 411 219 1187 1188 1107 47 1189 118 119 10 11 13
	0 45 38 1190 1191 1192 206 6 13
	46 14 18 48 1193 873 19 118 119 10 11 53 1194 13
	0 1195 1196 89 6 209
	22 14 1197 1198 871 295 728 25 1199 13
	22 1200 1201 951 10 11 12 13 25 1202
	22 1203 1204 1205 77 96 111 112 10 11 13 25 132
	22 1206 269 1207 6 36 10 25 1208
	0 1209 74 528
	0 14 1210 1211 1212 30
	0 371 1213 1214 1215 47 704 118 119 13
	0 100 1216 1217 1218 11
	0 1219 1220 1221 6 36 10 11
	0 113 1222 1223 1224 420 10 11 12 13
	0 100 1225 1226 692 6 36 13
	0 213 38 1227 1228 191 6 8 9 10
	22 1229 1230 6 315 10 11 25 1231
	0 1232 1233 1234 627 6 10 11 12 13
	0 127 1235 1236 953 1052 6 64 8 9 10 11 12
	22 6 209 25 1237 1238 1239 10 11 13
	0 127 38 1240 1241 310
	22 6 340 25 1242 1243 505 29 10 12
	0 26 1244 313 6 327 8 9
	0 37 38 1245 1246 212 152 6 126 13
	0 1247 1248 6 327
	0 72 1249 1250 1205 10 11
	0 86 1251 1252 4 5 6 315 8 9 10 11 12 13
	22 1253 1254 1255 77 10 11 25 132
	0 1256 1257 980 6 140 10 11 13
	0 37 1258 879 1259 6 10
	22 6 36 25 567 1260 1261 13
	0 100 648 1262
	22 14 1263 1264 1265 451 30 10 11 12 25 37 38
	0 1266 244 522 152 6 327
	22 14 30 31 25 100 1267 879 139
	0 37 1268 1269 953 1052 6 126 10 11 12
	0 37 38 1270 1271 62 479 6 90 10 11 12
	0 101 560 1272 935 6 36
	0 113 1273 1223 1274 420 47 791 10 11 12 13
	0 37 1275 1276 522 152 6 36
	0 105 106 1277 1278 1279 1280 77 509 111 112 10 11 12
	0 1281 549 1084 152 8 9 13
	0 1282 1283 522 152 6 64
	0 45 38 1284 1285 390 131 6 519 13
	22 77 25 1286 1287 1288 10 11
	22 14 30 25 1289 859 1290 10 11
	0 1291 1292 984 6 209
	0 1293 1294 1295 1296 47 1297 118 119 10 11 12 13
	22 6 90 25 59 38 1048 1298 231 29 10 13
	0 127 38 1299 1300 576 1142 6 360 10
	0 1301 1302 10
	0 1303 1304 165 152 6 13
	0 1 1305 879 1306 197 6
	0 113 1307 1308 1309 1310 47 117 10 11 12
	0 1311 1312 1313 6 13
	0 1314 1315 620 5 6 8 9 10 13
	0 1316 1317 1318 1319 6 10
	0 227 1320 1321 556 1322 77 1323 111 112
	0 100 1324 1325 167 10 13
	0 127 416 1326 576 197 6 7
	0 37 1327 1328 1329 6 10 11
	0 1 1330 124 1331 29 6 10 11 12
	0 1332 1333 1334 6 8 9 10 11
	0 37 38 1048 1335 347 29 6 192 10
	0 132 106 1336 74 1337 1066 13
	0 1338 1339 1340 6 315 10 13
	0 37 560 1341 1342 6 327 13
	0 1343 1344 390 181 6 36 10
	0 14 127 1345 56 1346 29 30 10 13
	22 1347 1348 1349 6 25 45
	0 113 219 1350 1351 1352 47 791 10 11 13
	0 59 160 1353 566 6 327
	46 6 48 1354 1355 152 53 1356
	0 32 1357 165 1142 10
	0 45 38 1358 1359 390 391 6 291 8 9
	22 6 84 25 1360 1361 505 29 10 11 12 13
	22 6 25 101 1362 1363 318 10
	0 37 1364 1365 212 152 6 13
	0 37 1366 1367 1368 10 11 13
	0 1369 1370 1371 6 140 10 11
	22 6 25 1372 1373 1019 10 11
	22 1374 1375 77 10 11 13 25 1376
	22 1377 1250 1378 77 10 11 13 25 132
	22 6 25 101 1098 1379 1380 13
	22 6 36 25 1381 1382 566
	0 14 37 1383 879 1384 197 30 202 13
	22 1385 1386 6 10 11 13 25 1387
	22 1388 165 152 6 340 13 25 1389
	22 47 25 1390 79 1391 951 10 11 12
	0 1392 1393 1092 951 47 10 11 12 13
	0 14 37 38 1394 1395 30 198
	0 100 1396 94 339 6 36 13
	0 14 132 106 1397 1398 109 1399 295 1400 10
	0 100 1401 1402 339 6 36 13
	22 6 36 25 85 1403 1404 1405 8 9 13
	0 1406 56 1407 6 327
	22 1408 1409 763 967 6 246 10 11 12 13 25 37
	0 1410 1411 313 6 8 9
	46 6 48 1412 10 53 1208
	0 14 59 1413 1414 62 479 30 198 10 11 12
	22 6 209 25 1415 1416 1239 8 9 10 11
	0 1417 1418 318 6 36 10
	0 902 1419 212 152
	0 639 1420 1421 111 112 13
	0 1422 1423 1424 546 77 111 112 10
	0 100 1425 1426 1427 6
	0 1428 1382 165 29 6 90 10
	0 14 1429 1430 282 30 13
	46 6 48 1420 1431 140 13 53 1432
	0 1 1433 1434 273 5 6 192 10 11 12 13
	0 37 648 1435
	0 1436 1437 1084 152 13
	0 37 263 1438 13
	0 132 106 1439 1440 1441 1442
	46 6 48 1443 899 53 1444
	22 6 25 37 1445 1446 390 967 10
	0 1447 1448 1449 47 118 119 10
	0 1450 1451 212 152 6 315
	0 101 1452 1453 1454 6 10
	0 14 86 1455 1456 30 202 8 9
	0 45 1457 893 4 5 6 209 10 11 12 13
	0 1037 1458 6 330
	22 6 299 25 708 1459 24
	22 6 25 59 38 562 1460 257 197 13
	0 1461 56 576 152 6 299 8 9
	0 100 149 1462 212 152
	22 1463 24 6 340 25 1464
	0 1465 244 191 10
	22 6 58 25 37 38 1466 795 89
	0 100 648 846 553
	0 1467 1468 1469
	0 1470 1471 189 6 10 11
	0 14 1472 585 1473 5 30 10 11 12
	0 72 607 1474 1475 10
	0 14 1476 1477 1239 30 36 10 11
	0 1108 1478 10
	22 6 25 32 1479 1086 10
	22 6 25 127 1480 1481 1482 13
	0 1483 1484 10
	22 1485 6 209 10 25 1486
	0 1487 893 1488 6 291 10 11 13
	0 1489 1490 1491 29 6 10 11 12
	0 37 648 848 165 197
	0 72 1492 1493 1494 77 509 10 11 13
	0 14 1495 1496 1497 444 295
	0 100 1498 1499 1500 197 6 13
	0 59 1501 186 165 5 10 13
	22 846 165 5 8 9 10 25 1314
	0 1 405 56 191 10
	0 14 113 1502 1503 1504 18 10 11 13
	0 14 100 258 1505 139 30 31
	0 1506 1507 1407 6 327
	0 1508 1509 1510 6 360 10 13
	0 1511 1512 1513 6 10 11
	0 1514 1515 191 6 36 10 11
	0 1516 1517 62 63 10 11 12
	0 14 100 1518 1519 899 30 36
	0 37 263 1520 339 6 291
	22 1521 1367 1522 6 315 10 11 13 25 100
	22 1379 1523 6 10 25 1524
	0 1525 1526 1527 6 13
	0 1528 1529 1530 1531 6 10 11 12
	0 132 1320 1532 1533 1442 77 380 13
	0 1534 1535 1536 47 118 119
	22 1537 77 787 111 112 25 1538
	46 14 30 48 1456 36 53 1539 13
	22 6 25 1540 1541 1542 197 13
	0 1543 398 953 5 8 9 10 11 12 13
	0 1544 1545 191 10
	0 37 38 1546 1547 62 502 6 246 10 11 12 13
	0 45 1548 1549 505 29 6 90 10 11 12 13
	22 1550 1551 1552 77 10 11 25 72
	0 1553 398 191 8 9 10 11
	22 1554 1555 1556 415 47 25 113 219
	22 1557 47 250 10 25 1558
	0 1559 1560 1561 6 315 10 11
	0 127 38 582 1562 191 10 13
	0 908 1563 390 1564 10 13
	0 113 1565 1566 1567 1077 47
	0 14 86 1568 1382 165 5 30 254 8 9 10
	0 970 1569 1570 488 6 64 8 9 10 11
	22 1571 896 197 6 25 1572
	0 1573 275 1574 47 534 10 11 13
	22 1575 1576 6 10 11 13 25 1577
	0 100 1578 1579 1580 6 396 10 13
	0 227 709 1581 870 1322 77 111 112
	0 59 38 1582 1583 1584 197 6
	22 14 1585 1586 692 30 36 13 25 59 38
	0 1587 1588 566 6 90
	0 14 1589 272 339 30 254 13
	0 14 132 1590 1591 1288 295 1400 10
	22 487 1592 197 13 25 1572
	0 964 1593 1594 6 126 10 13
	0 59 1595 1596 1584 197 6
	0 59 38 1597 1598 165 1599 10
	0 85 1600 56 318 8 9 10
	0 101 1601 1602 1603 6 330
	0 100 1604 1605 1606 6 10 11
	0 1607 1608 4 5 6 299 10 12
	0 37 842 1609 165 197
	0 132 106 1610 1611 741 111 112 10 11 13
	0 59 1612 859 1613 6 90 8 9 10 11
	46 6 48 1614 692 519 53 1615
	0 37 38 1616 1004 1617 206 6 13
	0 127 1324 1618 165 502 6 126 10
	22 1619 1620 1621 111 112 13 25 132
	0 1622 1623 62 63 6 84 10 12
	0 37 1624 893 953 5 10 11 12 13
	0 14 1625 1626 1627 18 19 10 11
	0 72 1628 1629 1630 111 112 10 11 13
	0 127 38 1631 1632 1633 197 6 13
	0 1634 1010 390 967 10 13
	22 1635 13 25 1037
	0 14 1636 1637 929 18 1638 13
	0 1639 846 1086 6 10 13
	0 1640 1641 6 396 13
	0 37 1642 1643 6 519 10 13
	22 77 1644 25 72 1645 1646 1288 10 11
	22 1647 1648 700 47 497 13 25 113 219
	0 14 432 1649 244 1650 30 8 9 13
	22 6 36 25 100 1651 1652 318 10
	22 6 25 1653 1654 1655 10 11
	22 14 30 25 1656 1657 212 152 13
	22 6 25 59 1658 1659 1660
	0 1661 1662 17 47
	0 337 1663 507 414 1296 10 13
	0 113 1664 1665 1666 47
	0 14 1667 1668 1669 30 10 11 13
	0 59 38 1670 56 576 1142 6 330 8 9 10
	0 86 38 1671 1672 854 131 6 360 8 9
	22 14 295 296 25 1673 1674 10
	46 6 48 1675 24 64 8 9 53 1676
	0 45 38 1677 1678 6 58 10
	22 1679 13 25 1037
	0 970 1680 1382 191 6 340 8 9 10
	0 1681 1682 189 10 11
	0 101 1683 1682 1684 6 10 11
	0 1685 1686 24 6 140 13
	22 1105 1687 1688 118 119 10 11 13 25 371
	0 37 263 346 1689 6 246
	0 37 1690 1691 1692 5 6 10 11 12 13
	0 14 86 1693 1694 1695 391 30 36 8 9 13
	0 1696 1697 24 6 36
	0 59 38 1698 1682 1699 6 10 11
	0 37 1700 1701 8 9 10 13
	0 113 219 1702 1703 1704 47
	22 1705 8 9 25 1706
	0 100 1707 1708 191 6 396 10 13
	0 37 38 1709 1710 196 197 6 64
	0 292 1711 1712 390 181 6 8 9 10
	0 59 38 1713 1714 1715 10 11
	0 1716 1717 165 5 6 58 10
	22 1083 1718 77 509 25 1719 13
	0 85 1720 56 1721 6 126 10 13
	0 1722 1723 1724 6 291 13
	0 14 1725 69 585 1726 30 8 9 10 11
	0 14 37 98 1727 30 198 10
	0 14 113 219 1728 848 931 18 421 10
	22 14 69 1729 363 30 254 8 9 10 11 25 970
	22 1730 1731 414 420 47 10 25 113
	22 47 1110 25 1732 795 1733
	0 1734 1735 935 6 192
	0 1736 1737 1738 336 47 791 11
	0 127 38 1739 1740 1741 1142 6 209 10 11 12
	0 1696 1742 1743 13
	0 72 1744 1745 556 1746 77 1747 111 112 10
	22 6 291 25 37 1748 1749 566 8 9
	0 101 1750 434 1751 6 10 13
	0 1559 1752 189 6 126 10 11
	0 1753 134 1754 77 787 13
	22 562 1755 1743 13 25 127 38
	22 6 25 1756 186 598 152 13
	0 37 38 1757 1758 1759 6 84 10 11
	22 1760 1562 576 206 6 90 13 25 127 38
	0 132 709 1761 77 1762
	0 45 1763 1764 191 6 360 10 11 13
	0 37 38 1765 1766 122 6 8 9 13
	0 132 106 1767 1768 109 1769 77 787 10
	0 1770 1771 6 299 10
	0 1772 1773 191 6 140 10 13
	0 148 1774 1775 8 9 10
	22 346 1776 6 25 1777
	0 14 1778 1779 165 479 30 202 8 9 10 13
	22 1780 1781 415 47 286 25 1782
	22 6 36 25 101 1783 838 318 8 9 10 11
	0 1784 1785 1786 6 8 9 10 11
	0 1787 1788 269 967 6 291 10
	0 371 1789 1609 1790 47 118 119
	22 648 977 1791 197 6 340 25 85
	22 1010 1792 25 1793
	0 113 1794 1795 414 951 47 144 10
	0 101 1796 56 1090 6 340 8 9 10 13
	22 1797 1798 1799 1800 10 11 12 13 25 337
	22 387 953 5 10 11 12 13 25 1801
	0 1802 1803 1804 6 13
	0 45 357 1805 1806 6 8 9 13
	0 100 1807 1808 1239 6 327 8 9 10 11 13
	0 1809 1810 165 152 6 140
	0 1811 1812 62 29 6 340 10 11 12
	0 1813 1814 1815 1816 47 286 10 11 12
	0 1817 1818 1819 47 286 13
	0 1820 1821 62 29 6 140 10 11 12
	22 47 791 25 113 1822 350 1823
	22 14 30 25 1824 1825 62 29 10 12
	22 14 1083 1826 295 509 111 112 25 1827
	22 1828 773 6 36 10 11 25 1829
	0 1830 879 196 197 6 90
	0 14 1831 1832 1833 295 111 112 13
	0 14 86 38 1834 1835 1836 152 30 8 9 13
	22 1837 1838 1107 47 218 118 119 10 11 25 411
	0 337 1839 1840 1841 10
	22 1526 946 197 6 8 9 25 1842
	0 1843 1844 1845 6
	22 6 327 25 1572 1846 1847 197 13
	0 890 1228 165 152 6
	0 45 433 1848 1849 6 36 13
	0 1850 306 873 118 119 10
	22 14 295 296 25 1851 1852 10 13
	0 100 1853 1854 6 58
	22 55 56 566 8 9 25 65
	0 100 670 1855 191 6 64 10
	0 100 1856 325 1857 197 6 13
	22 1858 553 6 330 25 1859
	0 85 1860 1006 13
	0 14 292 38 383 1861 566 30 36 8 9 13
	22 1452 1862 1863 29 6 10 25 100
	0 1864 903 904 685 13
	0 14 1865 1866 30 198 8 9 10
	22 14 1867 196 197 30 36 25 1868 13
	0 132 1869 1870 77 13
	0 14 113 1871 1872 414 997 18
	0 127 1873 1471 189 6 10 11
	0 1874 56 231 152 13
	0 1875 124 488 6 90 10 11
	0 908 1876 10
	0 1877 1878 10
	0 776 1609 414 1077
	22 1879 857 197 6 36 25 1880
	0 1881 1882 763 967 8 9 10 12
	0 59 1883 1884 10
	0 14 1885 1886 1887 295 111 112 10 11 13
	0 132 106 1888 1605 1889 10 11
	22 1890 62 502 8 9 10 11 12 25 1891
	22 6 25 37 1892 1893 80 13
	0 255 1894 390 181 10
	0 37 911 1895 1896 6 315 8 9 10
	0 1897 1898 1899 29 6 140 10 11 12 13
	0 1900 1545 1901 47 144 10 13
	0 59 38 1902 1903 8 9
	0 1467 1904 1905 77
	0 72 1906 755 1907 10 11
	0 1247 1908 620 685 6
	0 1909 1910 1911 6 10
	0 72 1912 1250 1205 10 11
	0 100 1913 1914 891 152 6 36 13
	22 6 25 890 1915 1916
	0 113 219 1917 275 1815 951 47 1918 10 11 12
	0 132 106 1277 1919 1920 1280 77 529 10 11 12
	46 6 48 1921 1922 29 209 10 11 12 13 53 1923
	0 1180 1924 1925 415 47 1918 13
	22 1926 1927 390 181 10 25 37 38
	22 1928 854 131 25 1929 13
	0 1037 848 566
	0 1930 1931 390 131 6 8 9 13
	0 1932 1933 212 152
	0 1934 1935 1936 6 140 10
	22 1937 899 13 25 998
	46 6 48 1938 24 53 1939 13
	0 1559 1940 318 10 11
	22 14 30 25 37 38 1941 1300 1942 29 10
	0 14 1943 1898 1944 29 30 10 11 12 13
	0 14 964 1945 1946 967 30 36 10
	0 954 1947 238 10 11
	0 72 1948 74 1949 1066
	22 47 534 25 1950 1951 1952 415
	0 1953 1292 984 6 315
	46 6 48 1954 36 10 53 629
	0 127 1347 1955 1956 6
	0 127 1957 1958 1959 627 6 10 11 12
	22 560 1960 1030 6 126 25 37
	0 411 219 1961 848 414 415 118 119 13
	0 1 1962 879 24 8 9
	0 1963 1964 147 47 1965
	0 14 100 1966 1967 505 29 30 202 10 11 12
	22 1774 56 165 627 10 25 45
	0 1968 1969 1970 6 13
	46 6 48 1971 566 340 13 53 1972
	0 132 1973 1974 1621 77 509 13
	0 72 1975 1976 13
	0 1977 1978 1979 77 111 112 10 11
	0 1696 1980
	0 1981 244 212 152
	22 6 25 1982 1983 1984 10 13
	0 1486 466 165 29 10
	0 1985 1986 1987 206 6 36 8 9 13
	0 1988 1010 1184 8 9 10
	0 132 106 1989 1990 1991 1992 77 579 10
	0 86 38 1993 1994 1995 391 6 8 9
	22 77 1747 25 1996 864 1997 10 11 13
	0 1544 56 1998 10 13
	0 1037 1167 566
	22 1999 2000 1221 8 9 10 11 25 59 38
	22 2001 2002 576 451 6 36 10 25 37
	46 6 48 2003 24 53 2004
	0 37 38 2005 513 692
	22 6 360 25 37 38 1263 2006 2007 451 10 11 12
	0 2008 1223 1922 29 6 519 10 11 12 13
	22 2009 1097 181 6 299 10 11 12 25 2010 13
	0 14 2011 2012 667 2013 18 19 10
	0 127 2014 2015 899 6 315 8 9
	0 2016 2017 857 197 8 9
	22 2018 165 197 25 2019 13
	0 37 38 2020 2021 165 152 6 36
	0 86 38 2022 2023 566 6 84 8 9
	22 2024 109 76 10 13 25 2025
	0 2026 626 2027 6 10 11
	0 2028 2029
	0 100 1009 2030 2031 131 6 13
	0 85 2032 1013 488 6 140 10
	0 26 2033 2034 6 8 9
	0 2035 848 873 10
	22 6 209 25 37 2036 2037 318 10
	22 2038 25 776
	0 14 65 650 2039 891 29 30 198 8 9 10 13
	0 337 2040 2041 2042 47 250 10 11
	22 2043 576 5 6 340 8 9 10 25 2044
	22 14 18 19 25 411 219 2045 1223 2046 420 118 119 10 11 12 13
	0 100 2047 2048 2049 6 13
	0 708 2050 2051 206 6 13
	22 14 30 25 2052 2053 2054 8 9 13
	0 86 2055 2056 196 197 6 340 8 9
	0 2057 2058 167 10 11 13
	0 37 38 2059 2060 2061 6 11
	22 2062 2063 77 25 1467
	0 2064 2065 857 197 6 140 11
	0 14 2066 2067 2068 295 11
	0 127 648 2069
	22 2070 2071 2072 47 218 25 113 219
	0 2073 2074 6 8 9
	22 2075 2076 339 6 291 8 9 25 59
	0 2077 2078 2079 6 327
	0 14 2080 898 2081 30
	46 14 30 48 2082 2083 391 254 53 2084
	0 2085 2086 1056 6 36 10
	0 411 2087 1840 2088 118 119 13
	22 6 25 86 2089 2090 620 29 8 9 10
	22 1453 122 6 25 2091
	0 86 98 2092 165 29 6 140 8 9 10 13
	0 2093 2094 505 29 6 126 10 12 13
	0 113 2095 1223 877 10 11
	0 14 2096 2097 1221 30 36 8 9 10 11 13
	22 2098 879 24 8 9 13 25 100
	0 45 560 2099 566 6 90
	22 2100 2101 414 951 47 250 10 25 113
	22 2102 139 6 340 25 2103 13
	0 14 2104 2105 30 31 10 13
	22 2106 1218 6 140 11 25 2107
	22 47 375 25 2035 2108 2109 10
	0 942 264 2110 152 6 327 13
	22 2111 77 529 111 112 10 25 2112 13
	22 77 25 105 1253 2113 1887 111 112 10 11
	0 669 2114 700 47 52 118 119
	0 2115 2116 2117 2118 6 10 11 12
	0 45 1783 2119 2120 6 8 9 10 11 13
	0 2121 2122 174 6 340 8 9 10 11
	0 100 648 2123 347 206 6 246
	0 127 560 2124 68 6 327
	0 132 106 2125 1065 109 76 77 614 10 13
	22 6 25 2126 2127 2128 152 8 9 13
	0 2129 2130 446 2131 77 111 112 10
	0 2132 2133 907 29 6 10 13
	22 77 1323 25 105 106 2134 2135 2136 1322 111 112
	0 14 45 38 2137 2138 30 13
	46 14 30 48 2139 2140 5 10 11 12 13 53 2141
	0 37 816 859 174 10 11
	0 85 560 244 566
	0 2142 824 566 6 36 8 9 13
	22 2143 2144 77 1747 13 25 132
	0 45 69 387 191 10 11 13
	0 233 846 1288 10
	0 2145 2146 2147 2148 47 2149 10 11 12 13
	0 14 2150 2151 2152 18 178 118 119 13
	0 2153 466 576 197 6 84 13
	0 251 2154 2155 6 8 9
	0 14 2156 2157 30 254 10
	0 1157 2158 139 6 36
	22 2087 848 644 1077 13 25 113
	0 37 38 2022 507 282 13
	0 2159 2160 984 6 36
	0 2161 2162 2163 47 13
	0 14 85 2164 2165 165 206 30
	22 6 36 25 2166 1895 576 5 10
	0 2167 1694 2083 391
	0 2168 2169 522 152 6 36
	0 2170 2171 2172 111 112 10 11 13
	22 2173 893 388 5 6 90 10 11 12 25 37
	0 14 37 38 2174 2175 1030 30 254 8 9 13
	22 2176 62 63 6 8 9 10 11 12 25 2177
	0 45 2178 2179 191 6 64 10
	0 2180 2181 2182 6 327
	22 6 25 852 2183 1135 197
	0 14 132 2184 2185 2186 295 571 111 112
	0 127 2187 2188 139 6 36
	0 2189 2190 1920 2191 77 557 10 11 12
	0 14 1572 2192 896 197 30
	0 2193 134 899 8 9 13
	22 898 899 8 9 25 2194
	0 2195 1174 10
	0 2195 2196 2197 6 10
	22 6 25 2198 2199 1786 8 9 10 11
	0 2200 99 10 13
	0 14 2201 2202 165 152 30 198 13
	22 6 25 2203 2204 692
	0 127 38 2205 893 953 5 10 11 12
	22 2206 2207 13 25 2208
	0 37 38 2209 2210 318 6 36 10
	0 1406 2211 2212 391 6
	0 2213 211 273 5 6 36 10 11 12 13
	0 1 1225 2214 2215 6 13
	0 2216 2217 191 6 8 9 10 11 13
	0 2218 2219
	0 14 113 2220 2221 873 18 1638 10 11
	0 2222 2223 956 6 36 10 13
	0 954 2224 2225 10 11 13
	0 2226 2227 899 6 8 9
	22 6 58 25 1514 2228 2229 10 11
	22 329 212 152 6 36 25 2230
	0 1801 2231 2232 5 6 10 11 12
	0 2233 2234 363 6 36 10 13
	0 2235 2236 899 6 327
	0 100 2237 1994 83 6 90
	0 2238 2239 6 246 13
	22 6 25 37 38 2022 2240 2241 345
	22 6 25 127 38 2242 2243 2244 10 11
	0 65 2245 2246 24 6 58 8 9
	0 72 2247 2248 77 323 111 112 10
	22 2249 313 6 36 8 9 25 2250
	0 1988 56 165 627 8 9 10
	0 14 100 2251 103 2252 30 198 10 11 13
	0 14 132 106 2253 2254 295 10 13
	0 37 38 2255 2256 566 6 58
	0 2257 1321 2258 77 136 10
	0 2259 2260 6
	0 708 2261 2262 6 315 13
	0 337 2263 2264 17 47 286
	22 77 25 2265 1788 2266 2267
	22 77 787 25 72 2268 2269
	0 72 2270 846 2271 77 380 10
	22 2272 2273 6 10 11 25 1681
	0 2274 2275 1221 6 340 10 11
	0 2276 2277 620 197 6
	22 69 2278 191 6 90 10 11 25 59
	0 132 106 2279 2280 793 77 10 11
	0 2281 2282 1542 197 6 13
	22 2283 1947 2172 111 112 10 11 13 25 227
	0 287 1609 2284 10
	0 37 38 2285 2286 189 6 396 10 11 13
	22 6 246 25 2287 2288 8 9
	0 100 2289 1652 165 152 6 64 8 9
	46 6 48 2018 2290 8 9 53 2291
	0 802 2292 2293 6
	0 65 38 2294 1484 8 9 10 13
	0 45 2295 2296 1042 627 6 10 11 12
	0 85 1774 1914 473 627 6 10
	0 132 106 2297 108 2298 77 10
	0 132 106 2299 2300 109 1066
	0 37 1883 848 318 10
	0 2301 859 756 10 11 13
	0 2302 1928 1738 336 118 119
	0 14 37 648 2303 231 197 30 36 13
	22 1083 1469 111 112 25 1827
	0 2304 2305 2306 6 10 11
	0 85 2307 2308 1427 6
	0 233 99 10
	0 2077 2309 313 6 299
	0 37 2310 2311 576 152 6 246 8 9
	0 1436 272 2312 152 6 36
	22 14 2313 2314 295 25 2315 13
	22 816 2316 71 6 90 10 11 13 25 59
	22 879 1431 6 140 25 2317 13
	0 37 38 2318 2319 2320 766 6 36 13
	0 2321 413 414 415 13
	0 14 2322 893 2323 5 30 198 10 11 12
	0 1877 2324 462 63 6 10 13
	0 100 974 2325 2273 6 10 11 13
	0 1640 601 231 197 13
	22 6 360 25 2326 859 1239 10 11
	0 14 72 1948 2327 2328 1066 295 509 13
	22 848 414 1077 25 1817
	0 411 2329 2330 1819 47 704 118 119
	22 2331 921 10 11 25 2332
	22 2333 2334 2335 6 8 9 10 11 25 37
	0 86 38 2336 2337 2338 6 8 9
	0 45 2339 244 2340 6 330 13
	22 2341 134 935 6 7 25 37 38
	46 14 30 48 2342 24 53 2343
	0 148 1601 795 692 8 9
	0 59 38 2344 2345 956 6 36 8 9 10
	0 14 45 38 2346 2347 189 30 31 8 9 10 11
	0 127 38 1245 244 2348 152 6
	0 2349 1878 10
	0 708 2350 576 206 6 84 13
	0 59 38 2351 2352 518 6 36 10 11
	0 2353 1652 873 47 1189 10
	0 432 2354 1382 165 5 6 36 8 9 10
	0 2355 2356 2357 6 8 9 10 11 13
	0 14 85 911 2358 30 202 8 9 10
	22 2359 2360 2361 6 8 9 25 37 38
	0 127 2362 244 4 5 6 340 10 12 13
	0 2363 2364 2365 1322 77
	0 2366 2367 1887 77 10 11
	0 45 2368 879 2369 197 6 8 9
	22 6 25 86 38 2370 848 473 29 8 9 10 13
	0 86 2371 2372 1371 6 315 8 9 10 11
	0 1725 2373 2374 6 36 8 9 10 13
	0 59 38 2022 346 566
	0 37 2375 74 2376 6 519 10
	22 2377 2378 318 6 36 10 11 25 59 38
	0 2379 2023 109 546 77 96 10
	22 77 1747 25 132 2380 1821 2381 76 10 11 12
	0 37 38 2382 2383 1221 6 36 10 11
	22 6 140 25 2384 1643 10 13
	0 14 1 1568 2385 1184 30 10
	0 37 38 2386 697 165 685 6 192
	22 14 18 25 113 2387 2388 2389 1296 10 11 12 13
	22 56 566 25 2390
	22 1720 846 165 627 10 25 100
	0 85 2391 2392 620 63 6 10 13
	22 2393 188 189 6 360 10 11 25 101
	46 6 48 2394 2395 10 53 32
	0 127 38 2396 2397 1230 6 140 10 11
	0 105 2398 1083 1112 546 111 112 10 12
	0 2399 1103 304 206
	0 37 2400 2401 576 197 6 36 13
	0 14 213 2402 2403 566 30 8 9 13
	0 14 902 2404 2405 152 30
	0 127 38 2406 2407 576 685 6 58 13
	0 14 100 2408 2409 390 131 30 13
	22 2410 2411 576 502 6 36 10 25 59
	0 2412 2413 2414 6 10 13
	0 2415 2416 2417 6 13
	22 6 299 25 2418 2419 189 10 11
	46 6 48 2420 318 10 11 53 2421
	0 85 1183 1775 10
	0 2422 2423 2424 1442 77 13
	0 14 2425 2426 30 254 10
	22 6 25 59 38 2427 2428 1086 10 11
	22 2429 109 1066 111 112 13 25 2430
	0 132 2431 846 870 871 77 111 112 13
	0 14 86 38 2432 1398 165 29 30 31 8 9 10
	0 2433 1419 2434 152 6
	0 14 2435 898 2081 30 13
	0 45 38 2436 2437 1184 6 140 10 11
	0 59 2438 2439 2440 10
	0 2441 879 24
	22 1601 2181 692 25 37
	0 86 2442 124 62 29 8 9 10 11 12
	22 2443 165 152 6 8 9 25 2444
	0 2445 2446 165 197 6 396 8 9
	0 2447 2448 1184 6 36 8 9 10
	0 101 2173 1958 1042 627 10 11 12
	0 113 219 2449 2450 2451 415 47
	22 6 36 25 2452 2453 165 1052 10
	0 132 2454 2455 2456 77
	0 85 2457 2458 318 6 315 10
	22 2459 893 2460 5 6 340 10 11 12 25 1
	0 2461 2256 1084 152 6 64 8 9 13
	46 47 48 683 2462 117 118 119 53 2463
	22 6 340 25 2464 2465 165 502 10 13
	22 6 25 37 38 2466 2467 24 8 9 13
	46 14 18 48 930 2468 10 53 2469
	0 37 38 2470 596 1056 6 209 10 11
	0 2390 1983 576 152 6 315
	22 6 58 25 100 2471 2472 8 9 10 13
	0 2473 2474 2475 6 36 10 11
	0 32 2476 488 6 327 10 13
	0 45 2477 2478 2479 6 10 11 13
	0 37 38 2406 2480 6
	22 2481 4 2482 6 340 10 11 12 25 2483
	46 14 30 48 2484 24 198 53 2485
	0 2486 2487 2488 10
	0 2489 2490 6 299
	0 37 38 2491 2492 363 6 396 10 13
	22 2493 1230 6 315 10 11 25 2494
	0 105 106 2495 2496 528 77 1747 111 112 13
	0 2497 346 41 10
	0 2498 2499 165 5 6 36 10 13
	0 132 2500 2501 2502 77
	22 47 286 25 2503 2504 10
	0 14 2505 2506 935 30 254
	0 14 2507 215 2508 1077 18 178 11
	0 127 38 2509 977 154 1142 6 10
	0 59 160 2510 899 6 396
	22 14 2300 2511 295 25 1061
	0 411 2512 2513 2514 47 118 119 10 11 13
	22 6 25 127 38 2515 2516 566 8 9
	0 14 2517 808 2518 30 10 11 13
	0 72 1249 2519 2520 10 11
	0 14 2521 2352 139 30 36 11
	0 85 2522 893 2523 5 6 10 11 12
	22 848 154 197 6 25 2524
	22 14 295 296 25 2525 2526 2527 111 112
	0 1514 893 191 10 11
	0 14 2528 2529 605 627 30 31 10 11 12 13
	0 72 2530 2531 395 10
	0 1464 2532 2533 6 299
	0 2534 2535 13
	0 2536 2537 2538 479 6 10 13
	0 1 2237 2539 139 6 140
	0 2540 578 1421 77 579
	22 6 140 25 45 38 2541 2542 2543 13
	22 77 579 25 72 2544 2545 95 13
	0 14 37 38 2546 930 1896 30 254 10 13
	22 6 140 25 100 2547 2548 83
	0 2549 2550 1080 6 36 13
	0 37 38 1048 2551 165 29 10 13
	22 149 2552 2553 391 6 25 100
	0 2554 569 2555 546 77 10 11 12
	22 2556 2557 6 246 10 11 25 2558 13
	22 14 1518 898 935 30 36 8 9 25 970
	0 45 38 2559 1010 238 8 9 10 13
	0 113 2560 2561 1224 420 47 286 10 11 12 13
	0 2562 2563 488 6 90 10 11
	0 927 2564 2565
	0 132 106 2566 2487 2567 77 509 111 112 13
	22 6 315 25 59 38 2568 1326 488 10 13
	0 37 2569 2228 2570 967 6 7 10 11 12
	22 6 36 25 2571 2572 212 152
	22 6 25 45 38 767 2573 769 181 10 11 12 13
	0 1 263 2574 1916 6
	0 852 2575 857 197 6 13
	0 132 106 2576 2577 1949 1066 77 11
	0 2578 2579 747 6 246 10
	46 77 48 2580 1469 323 53 2581
	0 1464 2181 692
	0 925 56 191 10
	22 14 30 31 25 59 38 562 2582 28 197 13
	22 2583 2584 566 6 36 25 127 38
	0 45 263 1844 2585 6 192 13
	22 77 579 25 72 2586 2587 1288 10 11
	22 6 90 25 2195 848 2588 29 10
	0 2589 2590 174 10 11 13
	0 14 2591 2592 30 10
	0 1 842 1357 24
	22 2593 2594 2595 6 519 10 25 100
	0 127 2596 2597 339 6 140
	22 6 330 25 59 38 2598 2599 191 8 9 10 11
	0 132 2380 2600 2601 76 77 509 10 11 12 13
	22 77 25 132 106 2602 2603 2604 1322 13
	22 14 295 25 72 2605 2606 2607 10
	0 2608 2609 83 6 84 13
	0 59 38 2610 2611 24 6 36 13
	0 2612 2613 566 6 13
	0 2614 2615 10
	0 59 38 1240 2616 313
	0 45 38 2617 2618 6 140 10
	0 132 106 2619 2620 10
	0 132 2621 2622 2623 77
	22 14 30 25 2624 1081 2625 29 8 9 10
	0 132 2626 2627 2628 77 10
	22 6 140 25 101 2629 901 390 391
	0 1176 2582 165 5 10 13
	0 132 106 2630 2631 1469 111 112
	0 1706 2632 8 9
	0 45 149 2633 2634 391 13
	0 2635 1908 2636 479 6 10 13
	0 2637 2638 1184 6 519 10 13
	0 14 2639 2640 576 152 30 198
	0 101 433 56 122 6
	0 14 37 38 2641 2642 2643 30 31 10
	22 2644 1806 6 25 1195
	0 2645 2646 6 10
	22 2647 2648 576 5 6 84 10 13 25 59
	0 14 72 2649 2650 2651 322 295 13
	0 2652 2653 1907 77 96 111 112 10 11 13
	22 2654 2655 984 13 25 59
	0 2656 2657 2658 6 8 9
	0 14 45 38 2659 2660 488 30 198 10 13
	22 2318 2661 857 197 6 25 37 38
	0 59 2662 1755 165 479 10 13
	22 2663 1687 2664 6 140 8 9 10 11 13 25 100
	0 2665 2666 24 6
	0 2667 2615 10
	0 213 38 1048 56 2668 6 36 8 9 10
	22 2669 2670 2671 77 10 11 25 132 106
	0 59 648 2672 13
	22 69 2673 1239 6 64 10 11 25 100
	0 2674 2675 528 11
	0 2665 2676 6 13
	22 2677 899 6 90 25 2678
	22 2679 885 165 5 6 36 10 25 100
	22 597 598 152 6 25 2680 13
	0 37 38 2681 2682 747 10 11 13
	0 37 2683 2684 566 6
	0 2685 856 857 197
	22 2686 2687 77 226 10 25 2688
	22 6 25 2689 56 2690 10
	46 14 18 48 2691 2692 10 53 287
	22 124 2414 10 11 13 25 2693
	0 2694 846 2695 13
	0 14 2696 2697 2698 766 30 31 13
	0 14 65 38 2491 2699 165 5 30 36 8 9 10
	0 2700 2701 2702 47 286
	0 2703 2704 165 29 6 327 10 13
	22 2705 2706 2707 152 6 360 13 25 37
	0 14 2708 2709 692 30 36
	22 6 246 25 2166 2710 10
	22 2711 2712 2713 6 8 9 10 11 25 148
	22 2714 1340 6 192 10 11 13 25 2715
	0 59 1962 2716 2717 6 8 9
	0 2718 56 1998 10 13
	0 14 2719 2720 2721 967 30 10 13
	0 59 38 2022 56 2722 152 6 140 13
	0 37 38 2723 2724 2725 10 11 13
	22 2726 2727 438 8 9 10 11 12 25 2728
	0 113 2729 1945 147 47 489
	0 2379 2730 109 546 77 529 10
	22 1382 191 6 360 10 25 2731
	0 1464 2732 692
	0 2733 2734 189 6 330 10 11 13
	0 2735 2736 1184 10 11 13
	0 37 2737 1682 189 10 11
	0 2738 2739 1561 6 36 10 11
	0 567 2416 339 6 246
	22 124 2740 29 6 36 10 11 12 25 2741
	0 14 2742 2743 1104 206 30 11
	0 2744 2745 1030 6 90
	0 611 2746 566 6 36
	0 14 37 2747 2748 891 29 30 202 10 13
	0 37 2749 2750 814 2482 6 10
	0 14 2084 2751 212 152 30
	0 2752 2753 363 6 58 8 9 10
	46 6 48 1004 2754 140 13 53 2755
	22 2114 2538 5 6 10 25 2756
	46 6 48 2090 2757 10 53 2758
	0 2759 2760 395 77 509 10 11 13
	0 113 219 2761 487 2762 415 47 704
	0 85 2763 2764 2765 6 10 11
	22 2766 1995 1207 6 10 25 2767 13
	0 37 1128 2768 6
	22 14 2769 2770 1184 30 36 10 11 25 37
	0 101 405 56 191 10
	0 45 38 2771 744 6 10
	0 37 38 2772 1174 8 9 10
	0 37 38 2773 2774 2775 152 6 13
	0 14 2776 2777 363 30 31 10 11 13
	0 85 2778 2779 1221 6 140 10 11
	0 72 2780 2781 1718 77 1644 11
	0 59 38 2782 2783 6 246 8 9 10 13
	0 2784 2785 1815 1816 47 674 10 11 12 13
	0 2786 2787 2788 6 10 13
	0 59 2789 2790 809 6 209 10 11
	22 6 25 127 2791 2792 2793 391 13
	0 1037 1044 231 152 13
	0 14 113 219 2794 2795 2796 1077 18 11
	0 14 2797 2798 566 30 202 13
	22 6 25 2799 2800 617 13
	0 14 2801 2802 2414 30 8 9 10 13
	0 371 2803 2804 2805 951 47 286 118 119 10 11 12 13
	0 2806 2807 891 197 6 327 13
	22 2808 6 25 2809
	22 6 36 25 45 38 2810 2811 318 10 11 13
	22 14 2812 2813 2814 5 30 198 10 11 12 13 25 85
	0 337 2815 848 2816 47 1297 10 13
	0 100 2817 2579 165 29 6 36 10 13
	0 2818 1766 24 8 9 13
	46 47 48 2753 2819 951 10 53 2820
	0 14 964 960 165 5 30 31 10
	0 14 37 38 2821 2822 2823 30 202 13
	0 2824 2825 165 29 10 13
	0 37 38 1048 2826 10
	0 2827 2828 2829 6 396 11
	0 37 38 2830 134 2543 13
	0 1640 1300 165 197
	0 1 2831 2832 62 63 10 11 12
	22 1766 208 6 519 13 25 2833
	0 2834 2835 2836 6 36 13
	0 65 38 2837 1879 857 197 6 36 8 9
	22 6 7 25 1725 650 1326 1936 8 9 10
	0 113 2838 2839 2840 47 791 10
	22 2841 532 10 11 13 25 1376
	22 2648 1896 6 140 8 9 10 13 25 2842
	22 2843 390 131 25 708
	0 37 38 2844 1623 857 197 6 90 13
	0 45 38 878 879 857 197
	0 100 2845 1581 2846 6
	0 2847 2848 2849 10 11 13
	0 72 2850 2851 727 77 1747 111 112 13
	0 132 2852 2724 2853 10 11 13
	0 14 1 2854 2855 953 5 30 36 10 11 12 13
	0 2856 2857 2695 77 2858 13
	46 77 48 2859 870 1066 53 2860
	0 14 100 2861 2862 35 30 31 11
	22 1353 566 6 36 8 9 25 2863
	22 77 136 25 132 106 2864 2865 2866
	0 37 2867 2868 1259 6 10
	0 14 2637 2869 30 202 10
	0 127 771 1357 165 29 10
	22 885 231 5 6 58 10 13 25 2758
	22 14 30 25 2343 879 2870
	22 2871 2872 196 197 6 90 25 37
	0 2860 846 528
	22 2873 2874 109 110 77 10 25 132 106
	0 14 2875 2876 2877 30 10 11
	0 1314 2878 8 9 10
	22 14 2879 2880 30 31 10 25 100
	0 182 1174 10
	0 2696 2881 857 197 6 36
	22 848 1819 25 1817
	0 37 258 384 24
	0 2882 678 165 206 6
	22 2883 2884 2885 10 11 13 25 127 38
	22 6 327 25 2886 893 326 8 9 10 11
	22 47 25 113 2887 1945 2888 336 13
	22 47 791 25 337 2889 1351 2890 1800 10 11 12
	0 14 101 2891 2892 318 30 10
	0 113 2893 1223 931 47 674 10 11
	22 2894 275 2895 118 119 10 11 13 25 411
	0 2896 2897 2898 197 6 64 13
	0 14 2899 2832 2900 30 10 11
	0 45 38 2901 808 763 967 10 11 12 13
	22 14 295 296 25 1155 2902 865 546 10 11 12
	0 2903 2904 313 6
	0 2905 2906 1086 6 10
	46 6 48 2907 318 340 10 53 2908
	0 2503 2162 414 420 10 13
	22 14 2039 576 29 30 31 10 25 2909
	0 2910 275 2911 47 10 11 13
	0 100 2339 2912 899 13
	22 6 25 2913 2914 857 197 13
	0 2915 1990 727 77 96
	0 2916 2917 896 197 6
	22 2918 2919 2920 6 36 25 45
	0 37 2921 2922 1561 6 36 10 11 13
	0 2923 2594 1056 10
	0 14 45 342 585 2924 152 30 11 13
	22 14 18 19 25 411 2925 2926 2927 118 119 10 11 13
	0 127 2928 2929 2930 6 10 11
	0 37 38 2931 2932 2933 6 246 10 11 13
	22 6 84 25 2934 275 2814 5 10 11 12 13
	0 2077 2935 24 13
	22 2936 6 7 8 9 10 25 2937
	0 927 354 2938 47 218
	22 6 36 25 101 2939 2940 62 29 8 9 10 11 12
	0 954 1367 1368 10 11
	22 1004 2941 206 6 140 25 2942
	22 47 489 25 113 219 2943 681 2944
	22 2945 2946 953 451 6 396 10 11 12 25 100
	0 37 38 1263 2947 2948 1599 6 36 10 11 12
	0 908 2949 2950 6 140 10
	0 1 2951 2952 664 6 140 8 9 10 11 13
	0 100 2953 2069 8 9
	0 2954 2955 1925 1816 47 375 10
	0 411 219 2956 275 1092 951 118 119 10 11 12
	46 6 48 2957 984 360 53 1506
	0 1640 2394 2034 6
	0 2958 186 2959 6 396
	22 6 140 25 101 2960 2961 339 13
	0 14 2962 2963 1724 30 36 13
	22 1024 275 953 5 10 11 12 25 37 38
	0 14 100 2891 2964 576 1142 30 31 10 13
	22 487 2965 197 6 246 25 1572
	0 37 2966 2967 363 6 36 10
	22 14 2968 1167 2969 30 25 37 38
	22 2970 921 6 7 10 11 25 954
	0 1559 2675 2971 6 140 10 11
	22 6 327 25 37 38 2022 848 2588 152
	22 14 30 36 25 2972 2973 2974 8 9 10 11
	0 2975 2976 1218 6 246 11
	0 2977 2221 953 5 6 36 10 11 12 13
	0 337 2978 272 1567 1077 118 119 13
	0 2979 859 174 10 11
	22 2980 487 17 25 113 219
	0 2981 2982 6 36 10
	0 14 100 2983 2984 576 29 30 254 10
	0 37 551 1766 24 13
	22 2985 846 2986 871 77 2858 25 132 106
	0 14 2987 2988 2989 766 30 36
	0 100 2990 848 576 1142 6 140 10
	0 14 132 2991 2992 2993 2994 295 728 10 11 12 13
	46 6 48 2516 165 29 10 53 1428
	0 113 219 2995 2996 10
	22 2610 2219 25 37 38
	0 2997 1474 576 197 6 330 13
	0 411 2998 2999 1925 997 47 286 118 119 13
	0 3000 3001 854 131 6 327 13
	0 292 3002 1878 8 9 10
	0 3003 3004 310 13
	0 14 127 3005 3006 1115 967 30 10 11 12 13
	22 6 246 25 101 3007 3008 935
	0 14 105 3009 3010 3011 295 111 112
	22 14 30 36 25 101 648 3012 3013 13
	22 3014 109 322 77 25 3015
	0 14 100 3016 3017 1340 30 36 10 11 13
	0 45 2966 1608 363 6 396 10
	22 1048 846 2376 6 58 10 25 37 38
	22 14 30 31 25 2425 3018 10
	0 14 213 38 1240 3019 3020 30 36 8 9
	22 3021 3022 2823 6 36 25 37 38
	0 72 3023 2175 3024 77 557
	22 3025 3026 47 10 25 932
	22 3027 124 318 10 11 25 45 38
	0 14 3028 3029 3030 30 36 10 13
	0 3031 56 488 6 36 8 9 10 13
	0 101 1883 56 3032 6 126 10
	22 3033 3034 174 6 10 11 25 59
	0 3035 2872 3036 1066 77 13
	0 32 3037 318 6 519 10 13
	0 14 148 1601 2327 122 30 8 9 13
	0 86 38 2546 2615 8 9 10 13
	22 14 2039 3038 30 25 708
	0 72 3039 3040 3041 13
	22 3042 3043 6 13 25 101
	0 132 3044 846 3045 76 77 96 10
	22 77 25 132 106 2299 3046 3047 1066
	22 14 18 178 25 113 3048 3049 3050 118 119 13
	0 1037 846 165 152
	0 1406 2582 576 152 6 90 13
	0 14 673 3051 3052 30 198
	0 132 106 3053 3054 3055 322 77 111 112
	22 1067 3056 29 6 10 25 3057
	22 3058 77 380 25 3059
	0 127 3060 3061 576 502 6 330 10
	0 1 3062 56 747 8 9 10 13
	0 3063 3064 528 13
	0 3065 3066 3067 285 47 10 13
	0 3068 1165 318 6 315 10 11
	0 100 1720 3069 1131 6 10 13
	22 2272 2395 6 10 11 25 2418
	22 3070 1067 363 6 140 10 25 101
	0 1 3071 1598 553 8 9
	0 72 3072 1250 3073 10 11 13
	0 14 132 3074 3075 295 10
	22 6 84 25 3076 3077 1368 10 11
	0 14 3078 3079 1469 295 509
	0 3080 3081 3082 6 84
	0 132 3083 3084 3085
	0 14 337 3086 3087 3088 18 178 10 11
	0 113 3089 3090 1925 3091 47 117 118 119 10 13
	0 3092 3093 1221 6 10 11 13
	22 1774 1775 10 25 37
	46 6 48 848 3094 29 291 10 53 2195
	0 3095 3096 3097 47 10 11
	0 3098 3099 1112 546 77 96 111 112 10 11 12
	0 45 38 3100 3101 62 63 6 315 8 9 10 11 12 13
	0 113 219 3102 487 3103 47
	0 132 3104 1821 2381 76 77 1747 10 11 12
	0 3105 3106 3107 951 47 10 11 12 13
	0 3108 3109 2479 6 10 11 13
	0 132 3110 3111 494 77 136 10 11 13
	0 113 219 3112 1652 17 47 286
	22 3113 122 6 25 3114
	0 2755 3115 2836 6 84 13
	22 3116 2682 2727 1142 10 11 12 25 37 38
	0 3117 3118 165 29 8 9 10 13
	0 14 2452 3119 3120 1052 30 10
	22 69 448 2357 6 10 11 13 25 1
	0 37 38 3121 56 3122 6 13
	46 14 295 48 2748 3123 110 10 53 3124
	0 2321 3125 414 415 47 2149 13
	0 942 1013 339 6 140
	0 100 648 1474 3126 206 6 126
	0 101 560 3127 3128 6 291 13
	0 3129 893 191 10 11
	0 3130 3131 3132 6 13
	22 3133 846 109 1322 13 25 132 106
	0 113 219 3134 3135 3136 47 144 10 11
	22 6 192 25 86 38 3137 3138 1792 8 9
	0 3139 2531 1849 6 84 13
	22 562 56 3140 6 519 25 45 38
	22 77 557 25 233 3141 1889 10
	0 599 3142 83 6 140
	22 6 58 25 3143 3144 189 10 11
	22 3145 6 8 9 25 3146
	0 2824 3147 390 181 10 13
	0 59 3148 346 165 1052 10
	"""
}
