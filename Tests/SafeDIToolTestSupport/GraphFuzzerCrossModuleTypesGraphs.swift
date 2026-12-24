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

// MARK: - Cross-module matrix: Types

extension GraphFuzzerCrossModuleTypes {
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
	@Instantiated#bBuilder#SendableInstantiator<B>
	@Instantiated#aBuilder#SendableInstantiator<A>
	@Instantiated#leaf#Box<Int>
	@Instantiated#reader#Reader
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Box<Int>>?
	@Instantiated#mid#Mid
	@Instantiated#a#SendableLazilyInstantiated<A>
	@Instantiated#otherBuilder#Instantiator<A>
	@Instantiated#leaf#Instantiator<Box<Int>>
	@Instantiated#leaf#LazilyInstantiated<LeafS>
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#anyBBuilder#SendableErasedInstantiator<(), AnyB>
	@Instantiated#second#Second
	@Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true)#anyCBuilder#SendableErasedInstantiator<(), AnyC>
	@Instantiated#a#A
	@Received(onlyIfAvailable: true)#leaf#(any AbsentP)?
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<LeafS>?
	@Instantiated#aBuilder#Instantiator<A>
	@Instantiated#other#A
	@Instantiated#leaf#Instantiator<LeafS>
	@Instantiated#cBuilder#SendableInstantiator<C>
	@Instantiated#a#LazilyInstantiated<A>
	@Instantiated#leaf#LeafS
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<LeafS>?
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<(), AnyA>
	@Instantiated#readerBuilder#Instantiator<Reader>
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self)#leaf#Box<Int>
	@Instantiated#bBuilder#Instantiator<B>
	@Instantiated#cBuilder#Instantiator<C>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self)#renamed#Box<Int>
	@Instantiated#leaf0#Box<Int>
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Box<Int>>?
	@Received(onlyIfAvailable: true)#leaf#Instantiator<Box<Int>>?
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#anyBBuilder#ErasedInstantiator<(), AnyB>
	@Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true)#anyCBuilder#ErasedInstantiator<(), AnyC>
	@Received#twin#LeafS
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<(), AnyA>
	@Received(onlyIfAvailable: true)#leaf#LeafS?
	@Instantiated#twin#LeafS
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true)#renamed#Instantiator<Box<Int>>?
	@Instantiated#a#LazilyInstantiated<any AP>
	@Instantiated#b#LazilyInstantiated<any BP>
	@Instantiated#leaf#LazilyInstantiated<Box<Int>>
	@Received#twin#LazilyInstantiated<Box<Int>>
	@Received(onlyIfAvailable: true)#leaf#Box<Int>?
	@Instantiated#twin#LazilyInstantiated<Box<Int>>
	@Received(onlyIfAvailable: true)#leaf#Instantiator<LeafS>?
	@Instantiated#b#SendableLazilyInstantiated<B>
	@Instantiated#a#SendableLazilyInstantiated<any AP>
	@Instantiated#midBuilder#Instantiator<Mid>
	@Instantiated#b#B
	@Instantiated#a#any AP
	@Instantiated#b#any BP
	@Received#leaf#LeafS
	@Instantiated#leaf#SendableLazilyInstantiated<LeafS>
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self)#leaf#LeafS
	@Instantiated#leaf0#LeafS
	@Instantiated#leaf0#LazilyInstantiated<LeafS>
	@Instantiated#b#LazilyInstantiated<B>
	@Instantiated#secondBuilder#Instantiator<Second>
	@Instantiated#twin#LazilyInstantiated<LeafS>
	@Instantiated#c#C
	@Received#twin#LazilyInstantiated<LeafS>
	@Received#leaf#LazilyInstantiated<LeafS>
	@Instantiated#c#LazilyInstantiated<C>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true)#renamed#LeafS?
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<(() -> Mark)?, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<@Sendable () -> Mark, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<Handler?, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<Handler?, AnyA>
	@Instantiated#engine#Engine
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<@Sendable () -> Mark, AnyA>
	@Instantiated#token#Token
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true)#renamed#Box<Int>?
	@Received#leaf#Box<Int>
	@Instantiated#c#SendableLazilyInstantiated<C>
	@Received#twin#Box<Int>
	@Received#leaf#SendableLazilyInstantiated<Box<Int>>
	@Instantiated#twin#Box<Int>
	@Instantiated#leaf#SendableLazilyInstantiated<Box<Int>>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self)#renamed#LeafS
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self)#renamed#Instantiator<LeafS>
	@Received#leaf#LazilyInstantiated<Box<Int>>
	@Received#leaf#Instantiator<Box<Int>>
	@Instantiated#deep#Deep
	@Instantiated#leaf0#LazilyInstantiated<Box<Int>>
	@Instantiated#twin#Instantiator<Box<Int>>
	@Received#twin#Instantiator<Box<Int>>
	@Instantiated#twin#Instantiator<LeafS>
	@Received#twin#Instantiator<LeafS>
	@Received#leaf#Instantiator<LeafS>
	@Received#leaf#SendableLazilyInstantiated<LeafS>
	@Instantiated#hub#Hub
	@Instantiated#provider#Provider
	@Instantiated#openerBuilder#Instantiator<Opener>
	@Instantiated#leaf#LazilyInstantiated<Leaf>
	@Instantiated#panelBuilder#Instantiator<Panel>
	@Received#leaf#LazilyInstantiated<Leaf>
	@Instantiated#leaf#Instantiator<Leaf>
	@Instantiated#leaf#Leaf
	@Received(onlyIfAvailable: true)#leaf#Instantiator<Leaf>?
	@Instantiated#leaf#SendableLazilyInstantiated<Leaf>
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Leaf>?
	@Received(onlyIfAvailable: true)#leaf#Leaf?
	@Received#leaf#Leaf
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Leaf>?
	@Received#leaf#Instantiator<Leaf>
	@Received#leaf#SendableLazilyInstantiated<Leaf>
	@Instantiated#panelBuilder#SendableInstantiator<Panel>
	@Instantiated#panel#Panel
	@Instantiated#panelLazy#LazilyInstantiated<Panel>
	@Instantiated#panelLazy#SendableLazilyInstantiated<Panel>
	@Instantiated#row#Row
	@Instantiated#readerBuilder#SendableInstantiator<Reader>
	@Instantiated#openerBuilder#SendableInstantiator<Opener>
	@Instantiated#hubBuilder#Instantiator<Hub>
	@Instantiated#hubBuilder#SendableInstantiator<Hub>
	@Instantiated#hubLazy#LazilyInstantiated<Hub>
	@Instantiated#hubLazy#SendableLazilyInstantiated<Hub>
	@Instantiated#providerBuilder#Instantiator<Provider>
	@Instantiated#providerBuilder#SendableInstantiator<Provider>
	@Instantiated#providerLazy#LazilyInstantiated<Provider>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<() -> Mark, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<() -> Mark, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<(() -> Mark)?, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<Handler, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<Handler, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<SendableHandler, AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<SendableHandler, AnyA>
	@Instantiated#b#SendableLazilyInstantiated<any BP>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self)#renamed#Instantiator<Box<Int>>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self, onlyIfAvailable: true)#renamed#Instantiator<LeafS>?
	"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `S~text`, an `@Instantiable` final class in the matrix kit’s own form, as the test matrix wrote it; `R~text`, any other declaration as the test matrix wrote it, its line breaks spelled `^`.
	static let declarationTable = """
	M~Library~~
	R~public final class Mark: @unchecked Sendable {^    public init() {}^}
	R~public typealias Handler = () -> Mark^public typealias SendableHandler = @Sendable () -> Mark
	R~public final class Stamp: Sendable {^    public init() {}^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	M~App~Library~
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	R~public protocol AP: AnyObject {}
	R~public protocol BP: AnyObject {}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: Handler?, a: any AP, b: any BP, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.second = second^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: any AP^    @Instantiated public let b: any BP^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	R~public final class AnyB {^    public init(_ value: B) { self.value = value }^    public let value: B^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable {^    public let stamp: Stamp^    public init(a: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	R~public final class AnyA: Sendable {^    public init(_ value: A) { self.value = value }^    public let value: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping SendableHandler, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<SendableHandler, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<SendableHandler, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	R~public final class AnyB: Sendable {^    public init(_ value: B) { self.value = value }^    public let value: B^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (@Sendable () -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	M~App~~
	R~@Instantiable^public struct LeafS: Instantiable, @unchecked Sendable {^    public init() {^    }^^    public let mark: Mark = Mark()^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	R~public final class Box<Element>: @unchecked Sendable {^    public init() {^    }^}
	R~@Instantiable^extension Box: Instantiable {^    public static func instantiate() -> Box<Int> { Box<Int>() }^}
	C~~A~Instantiable, @unchecked Sendable~public~0
	C~~B~Instantiable, @unchecked Sendable~public~1,2,3
	C~~Reader~Instantiable, @unchecked Sendable~public~4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~5
	C~~Mid~Instantiable, @unchecked Sendable~public~6,7,8
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: LeafS, reader: Reader, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leaf: LeafS^    @Instantiated public let reader: Reader^    @Instantiated public let twin: LeafS^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<LeafS>, second: Second, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.second = second^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated public let second: Second^    @Received public let twin: LeafS^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^}
	R~public protocol AbsentP: AnyObject, Sendable {}
	R~public final class AnyC: Sendable {^    public init(_ value: C) { self.value = value }^    public let value: C^}
	C~~A~Instantiable, @unchecked Sendable~public~9,10,11
	C~~B~Instantiable, @unchecked Sendable~public~12
	C~~C~Instantiable, @unchecked Sendable~public~9,13
	C~~Reader~Instantiable, @unchecked Sendable~public~14
	C~~Second~Instantiable, @unchecked Sendable~public~15
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~16,17,3
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<Box<Int>>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<Box<Int>>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^}
	C~~B~Instantiable, @unchecked Sendable~public~18,19,20
	C~~C~Instantiable, @unchecked Sendable~public~21,20
	C~~Reader~Instantiable, @unchecked Sendable~public~22
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,10,24
	R~public final class Box<Element>: @unchecked Sendable {^    public init(token: Token) {^        self.token = token^    }^    public let token: Token^}
	R~@Instantiable^extension Box: Instantiable {^    public static func instantiate(token: Token) -> Box<Int> { Box<Int>(token: token) }^}
	S~@Instantiable^public final class Token: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, leaf: LazilyInstantiated<Box<Int>>, aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~25,26,27,3
	C~~B~Instantiable, @unchecked Sendable~public~20
	C~~C~Instantiable, @unchecked Sendable~public~20
	C~~Reader~Instantiable, @unchecked Sendable~public~28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~29,5
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,30
	C~~A~Instantiable, @unchecked Sendable~public~26
	C~~B~Instantiable, @unchecked Sendable~public~27
	C~~C~Instantiable, @unchecked Sendable~public~23,4
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~5,8
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,31
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Instantiator<Box<Int>>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, leaf: Box<Int>?, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	R~@Instantiable^public struct LeafS: Instantiable {^    public init() {^    }^^    public let mark: Mark = Mark()^}
	R~public final class AnyA {^    public init(_ value: A) { self.value = value }^    public let value: A^}
	R~public final class AnyC {^    public init(_ value: C) { self.value = value }^    public let value: C^}
	C~~A~Instantiable~public~32
	C~~B~Instantiable~public~33,24,34
	C~~C~Instantiable~public~35
	C~~Reader~Instantiable~public~36
	C~~Second~Instantiable~public~15
	C~isRoot: true~Root~Instantiable~public~37,5
	C~~Mid~Instantiable~public~35,32,11
	C~~A~Instantiable, @unchecked Sendable~public~8,0
	C~~B~Instantiable, @unchecked Sendable~public~8,23
	C~~Reader~Instantiable, @unchecked Sendable~public~38
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~8,20,3
	R~public protocol AP: AnyObject, Sendable {}
	R~public protocol BP: AnyObject, Sendable {}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: any AP, b: any BP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: any AP^    @Instantiated public let b: any BP^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	C~generateDependencyTree: true~Mid~Instantiable~public~39,40
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32,41,24
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~33,20,41,42
	C~~C~Instantiable~public~20
	C~~Reader~Instantiable~public~43
	C~isRoot: true~Root~Instantiable~public~5,44
	C~~A~Instantiable, @unchecked Sendable~public~26,11
	C~~B~Instantiable, @unchecked Sendable~public~1,34
	C~~Second~Instantiable, @unchecked Sendable~public~45
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~37,21,5
	C~~Mid~Instantiable, @unchecked Sendable~public~6,46,36
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<LeafS>, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^    }^^    @Instantiated public let twin: LazilyInstantiated<LeafS>^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, aBuilder: SendableInstantiator<A>, reader: Reader, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated public let c: C^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let reader: Reader^    @Received public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf0: LazilyInstantiated<LeafS>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf0 = leaf0^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf0: LazilyInstantiated<LeafS>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self) public let leaf: LeafS^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~47,4
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~26
	C~~B~Instantiable, @unchecked Sendable~public~23
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~48,8
	C~~A~Instantiable, @unchecked Sendable~public~0,19,3,43
	C~~C~Instantiable, @unchecked Sendable~public~41,20
	C~~Reader~Instantiable, @unchecked Sendable~public~43
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~13,49
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~50,51,9,3
	C~~Reader~Instantiable, @unchecked Sendable~public~52
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~10,12,53
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~1,53
	C~~C~Instantiable, @unchecked Sendable~public~1,36
	C~~A~Instantiable, @unchecked Sendable~public~54,26
	C~~B~Instantiable, @unchecked Sendable~public~53,27,16,34
	C~~C~Instantiable, @unchecked Sendable~public~16
	C~~Reader~Instantiable, @unchecked Sendable~public~45
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~37,5
	C~~Mid~Instantiable, @unchecked Sendable~public~55,16,26,3
	C~~B~Instantiable, @unchecked Sendable~public~16,11
	C~~Reader~Instantiable, @unchecked Sendable~public~15
	C~~Second~Instantiable, @unchecked Sendable~public~14
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,56,54,24
	C~~A~Instantiable~public~57
	C~~B~Instantiable~public~16,58
	C~isRoot: true~Root~Instantiable~public~35,24
	R~@Instantiable^public struct LeafS: Instantiable, @unchecked Sendable {^    public init(token: Token?) {^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^    public let mark: Mark = Mark()^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, leaf: Instantiator<LeafS>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: SendableErasedInstantiator<(), AnyA>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let token: Token^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	C~~A~Instantiable~public~59,49,60,24
	C~~B~Instantiable~public~16,11,61
	C~~C~Instantiable~public~16
	C~~Reader~Instantiable~public~62
	C~~Second~Instantiable~public~45
	C~isRoot: true~Root~Instantiable~public~9,5
	C~~Mid~Instantiable~public~35,7
	C~generateDependencyTree: true~Mid~Instantiable~public~50
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~57,63,3,37
	C~~B~Instantiable~public~35,21,34
	C~~C~Instantiable~public~35,9
	C~~Reader~Instantiable~public~64
	C~isRoot: true~Root~Instantiable~public~48
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, leaf: Instantiator<LeafS>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, leaf: Instantiator<LeafS>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf0: Box<Int>, a: any AP, b: any BP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf0 = leaf0^        self.a = a^        self.b = b^    }^^    @Instantiated public let leaf0: Box<Int>^    @Instantiated public let a: any AP^    @Instantiated public let b: any BP^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, c: LazilyInstantiated<C>, aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.c = c^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	R~public final class Engine: Sendable {^    public init() {}^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: (() -> Mark)?, engine: Engine) {^        self.b = b^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(c: LazilyInstantiated<C>, renamed: (() -> Mark)?, secondBuilder: Instantiator<Second>, engine: Engine) {^        self.c = c^        self.renamed = renamed^        self.secondBuilder = secondBuilder^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let engine: Engine^    public let renamedMade: Mark?^}
	C~~C~Instantiable, @unchecked Sendable~public~1
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~65,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: SendableLazilyInstantiated<A>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: Handler?, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: Handler?^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: @escaping @Sendable () -> Mark) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~19
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: (@Sendable () -> Mark)?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: (@Sendable () -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~66,7,24
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, b: B, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~49
	C~~B~Instantiable, @unchecked Sendable~public~60,3
	C~~C~Instantiable, @unchecked Sendable~public~23
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~48
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, leaf: @escaping () -> Mark) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public init(bBuilder: Instantiator<B>, leaf: Handler?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(aBuilder: Instantiator<A>, leaf: Handler?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	C~isRoot: true~Root~Instantiable~public~67
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, b: LazilyInstantiated<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, reader: Reader, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.secondBuilder = secondBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    @Instantiated public let reader: Reader^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, b: SendableLazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, second: Second) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.second = second^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~68,7
	R~public final class Engine {^    public init() {}^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, a: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: A^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, renamed: (() -> Mark)?, engine: Engine) {^        self.anyBBuilder = anyBBuilder^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    @Instantiated public let engine: Engine^    public let renamedMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~12,69
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping () -> Mark) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~48
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: @escaping () -> Mark) {^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~57,63,3
	C~~B~Instantiable, @unchecked Sendable~public~35
	C~~C~Instantiable, @unchecked Sendable~public~35
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~10
	C~~B~Instantiable, @unchecked Sendable~public~12,1,3,58
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: @escaping @Sendable () -> Mark, renamed: @escaping @Sendable () -> Mark) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.renamed = renamed^        self.leafMade = leaf()^        self.renamedMade = renamed()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Forwarded public let leaf: @Sendable () -> Mark^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self) public let renamed: @Sendable () -> Mark^    public let leafMade: Mark^    public let renamedMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~70,69
	C~~C~Instantiable, @unchecked Sendable~public~70
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, second: Second, engine: Engine) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.second = second^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: (@Sendable () -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping @Sendable () -> Mark) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self) public let renamed: @Sendable () -> Mark^    public let renamedMade: Mark^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1
	C~~Token~Instantiable, @unchecked Sendable~public~
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~2,10,24
	C~~B~Instantiable, @unchecked Sendable~public~71
	C~~Reader~Instantiable, @unchecked Sendable~public~72
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~71,48
	C~~Mid~Instantiable, @unchecked Sendable~public~6,7
	C~~A~Instantiable~public~32,24
	C~~B~Instantiable~public~33,16,42,69
	C~~Reader~Instantiable~public~73
	C~generateDependencyTree: true~Root~Instantiable~public~44,41,48
	C~~Mid~Instantiable~public~16,73
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: A, leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LeafS^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(readerBuilder: Instantiator<Reader>, leaf: LazilyInstantiated<LeafS>?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.readerBuilder = readerBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~46
	C~~B~Instantiable, @unchecked Sendable~public~8,74,16,11
	C~~Second~Instantiable, @unchecked Sendable~public~38
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~2,10
	C~~B~Instantiable, @unchecked Sendable~public~12,23,3
	C~~Reader~Instantiable, @unchecked Sendable~public~73
	C~~Second~Instantiable, @unchecked Sendable~public~73
	C~~Mid~Instantiable, @unchecked Sendable~public~41,6,7,11
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~32
	C~~B~Instantiable, @unchecked Sendable~public~2,24
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~41,23
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~57
	C~~B~Instantiable, @unchecked Sendable~public~63,9
	C~~C~Instantiable, @unchecked Sendable~public~1,21
	C~~Mid~Instantiable, @unchecked Sendable~public~13,24
	C~~B~Instantiable, @unchecked Sendable~public~33,35,75
	C~~C~Instantiable, @unchecked Sendable~public~35,76
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~5,2,77
	C~~Mid~Instantiable, @unchecked Sendable~public~1,78,3
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, leaf: LazilyInstantiated<LeafS>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: Instantiator<LeafS>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LeafS^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Token~Instantiable~public~
	C~~A~Instantiable~public~26,27,41
	C~~B~Instantiable~public~71,13,8
	C~~C~Instantiable~public~13
	C~~Reader~Instantiable~public~31
	C~generateDependencyTree: true~Root~Instantiable~public~71,35,24
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, cBuilder: SendableInstantiator<C>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>, anyABuilder: ErasedInstantiator<(), AnyA>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.renamed = renamed^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~10,12,24
	C~~B~Instantiable, @unchecked Sendable~public~16,75
	C~~Reader~Instantiable, @unchecked Sendable~public~30
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~77,2,48
	C~~Mid~Instantiable, @unchecked Sendable~public~35,43
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~37,57
	C~~B~Instantiable, @unchecked Sendable~public~24,34
	C~~Reader~Instantiable, @unchecked Sendable~public~79
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~21,48
	C~~Mid~Instantiable, @unchecked Sendable~public~1,22
	C~generateDependencyTree: true~A~Instantiable~public~57
	C~~B~Instantiable~public~63
	C~~Reader~Instantiable~public~15
	C~isRoot: true~Root~Instantiable~public~18,5
	C~~Mid~Instantiable~public~20,24,80
	R~@Instantiable^public struct LeafS: Instantiable, @unchecked Sendable {^    public init(token: Token) {^        self.token = token^    }^^    @Received public let token: Token^    public let mark: Mark = Mark()^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, aBuilder: SendableInstantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let token: Token^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let token: Token^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, leaf: LeafS?, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^    @Instantiated public let second: Second^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, b: SendableLazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.mid = mid^    }^^    @Instantiated public let token: Token^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~0,43
	C~~B~Instantiable, @unchecked Sendable~public~41,11
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~5
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received public let leaf: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.engine = engine^    }^^    @Instantiated public let a: A^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Instantiated public let a: A^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, leaf: Box<Int>, anyBBuilder: ErasedInstantiator<(), AnyB>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class Deep: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	R~@Instantiable^public struct LeafS: Instantiable {^    public init(token: Token) {^        self.token = token^    }^^    @Received public let token: Token^    public let mark: Mark = Mark()^}
	C~generateDependencyTree: true~A~Instantiable~public~26
	C~~B~Instantiable~public~71,27,24,36
	C~isRoot: true~Root~Instantiable~public~71,48
	C~~Mid~Instantiable~public~9,16,26
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Box<Int>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, aBuilder: Instantiator<A>, other: A, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.second = second^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let second: Second^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, cBuilder: Instantiator<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, midBuilder: Instantiator<Mid>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let token: Token^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LeafS^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~10,3
	C~~Mid~Instantiable, @unchecked Sendable~public~20
	C~~A~Instantiable, @unchecked Sendable~public~53,26,24,69
	C~~B~Instantiable, @unchecked Sendable~public~53,27,69
	C~~Mid~Instantiable, @unchecked Sendable~public~21,6
	C~~A~Instantiable, @unchecked Sendable~public~57,63
	C~~B~Instantiable, @unchecked Sendable~public~1
	C~~Reader~Instantiable, @unchecked Sendable~public~81
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~5,8
	C~~Mid~Instantiable, @unchecked Sendable~public~20,41,24
	C~~A~Instantiable, @unchecked Sendable~public~0,24
	C~~B~Instantiable, @unchecked Sendable~public~21,19
	C~~C~Instantiable, @unchecked Sendable~public~13,36
	C~~Mid~Instantiable, @unchecked Sendable~public~9,20,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~10,12
	C~~B~Instantiable, @unchecked Sendable~public~8,20,3
	C~~Reader~Instantiable, @unchecked Sendable~public~82
	C~~Mid~Instantiable, @unchecked Sendable~public~8,35,32
	C~~B~Instantiable, @unchecked Sendable~public~71,33,21
	C~~C~Instantiable, @unchecked Sendable~public~35,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~71,5
	C~~Mid~Instantiable, @unchecked Sendable~public~1,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, anyBBuilder: ErasedInstantiator<(), AnyB>, renamed: Handler?, engine: Engine) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.renamed = renamed^        self.engine = engine^        self.leafMade = leaf?()^        self.renamedMade = renamed?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^    public let renamedMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~33,67,58,69
	C~~C~Instantiable, @unchecked Sendable~public~67
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~48
	C~~Mid~Instantiable, @unchecked Sendable~public~1,0
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, leaf: @escaping Handler) {^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26
	C~~A~Instantiable~public~26,27
	S~@Instantiable^public final class B: Instantiable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, renamed: (() -> Mark)?, engine: Engine) {^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    @Instantiated public let engine: Engine^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateMock: true~Root~Instantiable~public~48
	C~~Mid~Instantiable~public~20,57
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, engine: Engine) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~68,69
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<Handler?, AnyA>, leaf: Handler?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler?, AnyA>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~48
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,0,3
	C~generateMock: .public~A~Instantiable~public~26,11,83
	C~~B~Instantiable~public~27,13,24
	S~@Instantiable^public final class Reader: Instantiable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	C~~Deep~Instantiable~public~69
	C~~Root~Instantiable~public~5
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, readerBuilder: Instantiator<Reader>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self) public let renamed: @Sendable () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: @escaping Handler, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: Handler^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, reader: Reader, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.reader = reader^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let reader: Reader^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: @escaping @Sendable () -> Mark, deep: Deep) {^        self.b = b^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public init(c: SendableLazilyInstantiated<C>, aBuilder: SendableInstantiator<A>, renamed: (@Sendable () -> Mark)?) {^        self.c = c^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~1
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateMock: .public~Deep~Instantiable, @unchecked Sendable~public~69
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~66,7,11
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, a: LazilyInstantiated<A>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, secondBuilder: Instantiator<Second>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.secondBuilder = secondBuilder^        self.engine = engine^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: @escaping Handler, engine: Engine) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received public let leaf: Handler^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~16,17,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, readerBuilder: Instantiator<Reader>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32
	C~~B~Instantiable, @unchecked Sendable~public~33,1,24,11
	C~~Root~Instantiable, @unchecked Sendable~public~48
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, renamed: @escaping SendableHandler) {^        self.b = b^        self.readerBuilder = readerBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~74,23
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>) -> A { A(anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping () -> Mark, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: () -> Mark^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: (() -> Mark)?, deep: Deep) {^        self.b = b^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    @Instantiated public let deep: Deep^    public let leafMade: Mark?^}
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~74
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~23
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark) -> A { A(anyBBuilder: anyBBuilder, leaf: leaf) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: @escaping () -> Mark) {^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateMock: true~Root~Instantiable~public~5
	C~~Mid~Instantiable~public~16,26
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, leaf: @escaping SendableHandler, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Handler?, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: (() -> Mark)?, deep: Deep) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf?()^    }^^    public static func mock(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: (() -> Mark)?, deep: Deep) -> A { A(anyABuilder: anyABuilder, leaf: leaf, deep: deep) }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    @Instantiated public let deep: Deep^    public let leafMade: Mark?^}
	C~~Deep~Instantiable, @unchecked Sendable~public~69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~5
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, anyBBuilder: ErasedInstantiator<(), AnyB>, renamed: SendableHandler?, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.renamed = renamed^        self.deep = deep^        self.leafMade = leaf()^        self.renamedMade = renamed?()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    @Instantiated public let deep: Deep^    public let leafMade: Mark^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, leaf: @escaping () -> Mark, readerBuilder: Instantiator<Reader>, second: Second) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.second = second^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable {^    public init(renamed: @escaping () -> Mark) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Second: Instantiable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~57,69
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~63,16,69
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, a: LazilyInstantiated<any AP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: LazilyInstantiated<any AP>^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^    }^^    public static func mock(bBuilder: SendableInstantiator<B>) -> A { A(bBuilder: bBuilder) }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~~Second~Instantiable, @unchecked Sendable~public~62
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~13,49,24,11
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~26,69
	C~~B~Instantiable, @unchecked Sendable~public~27,61
	C~~Root~Instantiable, @unchecked Sendable~public~59,1,0
	R~@Instantiable^public struct LeafS: Instantiable {^    public init(token: Token?) {^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^    public let mark: Mark = Mark()^}
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: LazilyInstantiated<LeafS>, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    public static func mock(leaf: LazilyInstantiated<LeafS>, bBuilder: Instantiator<B>) -> A { A(leaf: leaf, bBuilder: bBuilder) }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~~B~Instantiable~public~71,9,27,13,3,58
	C~~Second~Instantiable~public~52
	C~generateMock: true~Root~Instantiable~public~71,48
	C~~Mid~Instantiable~public~9,20,7
	S~@Instantiable^public final class Token: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: LeafS, renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.renamed = renamed^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: LeafS^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LeafS, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: LeafS^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let token: Token^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LeafS^}
	C~~A~Instantiable~public~32,25
	C~~B~Instantiable~public~71,33,16,84
	C~~Mid~Instantiable~public~16,26,3
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, second: Second, twin: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^    @Received public let twin: Instantiator<LeafS>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, leaf: Instantiator<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, renamed: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self, onlyIfAvailable: true) public let renamed: Instantiator<LeafS>?^}
	C~generateMock: true~A~Instantiable~public~49,83
	C~~B~Instantiable~public~71,60,58
	C~~Second~Instantiable~public~31
	C~~Root~Instantiable~public~71,8,48
	C~~Mid~Instantiable~public~35,32,38
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, reader: Reader, engine: Engine) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.engine = engine^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, reader: Reader, engine: Engine) -> A { A(anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder, reader: reader, engine: engine) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	C~~Reader~Instantiable, @unchecked Sendable~public~36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~23,10,11
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.twin = twin^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: LazilyInstantiated<Box<Int>>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>) -> A { A(anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	C~~B~Instantiable~public~71,20
	C~~C~Instantiable~public~8,20
	C~~Reader~Instantiable~public~81
	C~~Mid~Instantiable~public~16,17,24
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: any AP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: any AP^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(readerBuilder: Instantiator<Reader>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    public static func mock(bBuilder: Instantiator<B>) -> A { A(bBuilder: bBuilder) }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, cBuilder: Instantiator<C>, anyABuilder: ErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LeafS^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, a: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let a: A^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, engine: Engine) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.engine = engine^    }^^    public static func mock(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, engine: Engine) -> A { A(bBuilder: bBuilder, cBuilder: cBuilder, engine: engine) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let engine: Engine^}
	C~~B~Instantiable, @unchecked Sendable~public~35,22,34,69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~37,5
	C~~Mid~Instantiable, @unchecked Sendable~public~23,7,24
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, leaf: Box<Int>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let twin: Box<Int>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.twin = twin^    }^^    @Instantiated public let a: A^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf0: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf0 = leaf0^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf0: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.renamed = renamed^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, anyBBuilder: ErasedInstantiator<(), AnyB>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.twin = twin^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let mid: Mid^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~46
	C~~B~Instantiable, @unchecked Sendable~public~23,34,69
	C~~Reader~Instantiable, @unchecked Sendable~public~62
	C~~Root~Instantiable, @unchecked Sendable~public~37,21,48
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,3,62
	C~~A~Instantiable, @unchecked Sendable~public~85,8,32,69
	C~~B~Instantiable, @unchecked Sendable~public~33,86,69
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,69
	C~~B~Instantiable, @unchecked Sendable~public~27,8
	C~~C~Instantiable, @unchecked Sendable~public~20,31
	C~~Mid~Instantiable, @unchecked Sendable~public~6,46,84,25
	C~generateMock: .public~A~Instantiable~public~26,27,25
	C~~B~Instantiable~public~20,84
	C~~Reader~Instantiable~public~4
	C~~Mid~Instantiable~public~20,7,3
	C~~A~Instantiable, @unchecked Sendable~public~57,36
	C~~B~Instantiable, @unchecked Sendable~public~53,63,34
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~37,5
	C~~Mid~Instantiable, @unchecked Sendable~public~54,55,23,10
	C~generateMock: .public~A~Instantiable~public~21,32,33,79,69
	C~~B~Instantiable~public~20,3
	C~~C~Instantiable~public~21,20
	C~~Mid~Instantiable~public~16,17
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, cBuilder: Instantiator<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, leaf: LazilyInstantiated<Box<Int>>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let mid: Mid^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~0
	C~~B~Instantiable, @unchecked Sendable~public~19,69
	C~~C~Instantiable, @unchecked Sendable~public~13,52
	C~~Mid~Instantiable, @unchecked Sendable~public~35,32,24
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.reader = reader^        self.engine = engine^    }^^    public static func mock(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, reader: Reader, engine: Engine) -> A { A(bBuilder: bBuilder, cBuilder: cBuilder, reader: reader, engine: engine) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, twin: Instantiator<Box<Int>>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: Instantiator<Box<Int>>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.second = second^    }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: SendableLazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    public static func mock(bBuilder: Instantiator<B>, leaf: SendableLazilyInstantiated<Box<Int>>) -> A { A(bBuilder: bBuilder, leaf: leaf) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~33,28
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~16
	C~generateMock: .public~Second~Instantiable, @unchecked Sendable~public~43
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~23,10,11
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(reader: Reader, twin: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let reader: Reader^    @Received public let twin: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: Box<Int>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let twin: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<LeafS>, b: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^    }^^    public static func mock(leaf: LazilyInstantiated<LeafS>, b: LazilyInstantiated<B>) -> A { A(leaf: leaf, b: b) }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let b: LazilyInstantiated<B>^}
	C~~B~Instantiable, @unchecked Sendable~public~53,16,24
	C~~Reader~Instantiable, @unchecked Sendable~public~64
	C~~Second~Instantiable, @unchecked Sendable~public~36
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,11
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, leaf: Box<Int>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let leaf: Box<Int>^    @Received public let twin: Box<Int>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.twin = twin^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let twin: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	R~public protocol AbsentP: AnyObject {}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LeafS^}
	S~@Instantiable^public final class Deep: Instantiable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: C^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: LeafS^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyCBuilder = anyCBuilder^        self.a = a^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, aBuilder: SendableInstantiator<A>, other: A, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let token: Token^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	C~~B~Instantiable, @unchecked Sendable~public~74,24,11
	C~~Second~Instantiable, @unchecked Sendable~public~43
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, readerBuilder: Instantiator<Reader>, leaf: (any AbsentP)?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, leaf: LazilyInstantiated<LeafS>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Instantiated public let leaf: LeafS^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LeafS, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LeafS^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, b: LazilyInstantiated<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: Instantiator<A>, twin: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: Instantiator<LeafS>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.second = second^    }^^    public static func mock(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, second: Second) -> A { A(b: b, c: c, second: second) }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Box<Int>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.renamed = renamed^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Box<Int>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, leaf0: Box<Int>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf0 = leaf0^        self.leaf = leaf^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let leaf0: Box<Int>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.deep = deep^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, deep: Deep) -> A { A(anyBBuilder: anyBBuilder, reader: reader, deep: deep) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.second = second^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let second: Second^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~0,69
	C~~B~Instantiable, @unchecked Sendable~public~19,13,24
	C~~C~Instantiable, @unchecked Sendable~public~13
	C~~Second~Instantiable, @unchecked Sendable~public~22
	C~~Root~Instantiable, @unchecked Sendable~public~5
	C~~Mid~Instantiable, @unchecked Sendable~public~20,57,11
	C~generateMock: .public~A~Instantiable~public~57
	C~~B~Instantiable~public~63,35,14
	C~~C~Instantiable~public~35,81
	C~~Root~Instantiable~public~48
	C~~Mid~Instantiable~public~13,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<Box<Int>>, readerBuilder: Instantiator<Reader>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LeafS, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^    }^^    @Instantiated public let twin: LeafS^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader, twin: LeafS, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^    @Received public let twin: LeafS^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, cBuilder: Instantiator<C>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, anyABuilder: SendableErasedInstantiator<(), AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, renamed: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.renamed = renamed^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self) public let renamed: Instantiator<LeafS>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self, onlyIfAvailable: true) public let renamed: Instantiator<LeafS>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, anyABuilder: ErasedInstantiator<(), AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^}
	C~~A~Instantiable~public~9,57,3
	C~~B~Instantiable~public~9,63,16,11
	C~~Reader~Instantiable~public~79
	C~generateMock: true~Root~Instantiable~public~35
	S~@Instantiable^public final class A: Instantiable {^    public init(b: LazilyInstantiated<B>, leaf: LazilyInstantiated<LeafS>?) {^        self.b = b^        self.leaf = leaf^    }^^    public static func mock(b: LazilyInstantiated<B>, leaf: LazilyInstantiated<LeafS>?) -> A { A(b: b, leaf: leaf) }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	C~~B~Instantiable~public~21,61
	C~generateMock: true~Root~Instantiable~public~48,59
	C~~Mid~Instantiable~public~35,9,11
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,24,36
	C~~B~Instantiable, @unchecked Sendable~public~33
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~6
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: Instantiator<Box<Int>>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, leaf: SendableLazilyInstantiated<Box<Int>>, readerBuilder: Instantiator<Reader>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	C~~A~Instantiable, @unchecked Sendable~public~49,52
	C~~B~Instantiable, @unchecked Sendable~public~71,60
	C~~C~Instantiable, @unchecked Sendable~public~21,16
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~71,23,7,11
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~87,32,11,83
	C~~B~Instantiable, @unchecked Sendable~public~33,24,88
	C~~Second~Instantiable, @unchecked Sendable~public~52
	C~~Root~Instantiable, @unchecked Sendable~public~35
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~0,36,69
	C~~B~Instantiable, @unchecked Sendable~public~20,69
	C~~Root~Instantiable, @unchecked Sendable~public~9,5
	C~~Mid~Instantiable, @unchecked Sendable~public~6,22
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.renamed = renamed^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let second: Second^}
	C~generateMock: true~A~Instantiable~public~2,32
	C~~Second~Instantiable~public~73
	C~~Root~Instantiable~public~41,35,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, cBuilder: SendableInstantiator<C>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.renamed = renamed^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.second = second^    }^^    @Received public let leaf: LeafS^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: SendableLazilyInstantiated<LeafS>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: SendableLazilyInstantiated<LeafS>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let leaf: Instantiator<LeafS>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~46,9,3,69
	C~~B~Instantiable, @unchecked Sendable~public~74
	C~~C~Instantiable, @unchecked Sendable~public~23,21
	C~~Mid~Instantiable, @unchecked Sendable~public~23
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>, b: SendableLazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, leaf: SendableLazilyInstantiated<Box<Int>>, c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.c = c^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, leaf: Instantiator<Box<Int>>, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<any AP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.second = second^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, c: C, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~26,41,69
	C~~B~Instantiable, @unchecked Sendable~public~35,3
	C~~Mid~Instantiable, @unchecked Sendable~public~23,8
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, aBuilder: Instantiator<A>, leaf: LazilyInstantiated<Box<Int>>, twin: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: LazilyInstantiated<Box<Int>>^    @Received public let twin: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.midBuilder = midBuilder^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~23
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~30
	C~generateMock: .public~Second~Instantiable, @unchecked Sendable~public~4
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~5
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~16,26,24,11
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~46,83
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~74,35,9
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~35
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~64
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~16,17,56,54,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~37,53,32,33,24
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~71,1,34
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~1,64
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~79
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~71,5
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~21,16,26
	C~generateDependencyTree: true~Mid~Instantiable~public~50,51,9
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32,33,37
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~35,3,58,34
	C~generateMock: true~Root~Instantiable~public~48,21
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,15,11
	C~~B~Instantiable, @unchecked Sendable~public~18,27
	C~~C~Instantiable, @unchecked Sendable~public~9,35
	C~~A~Instantiable, @unchecked Sendable~public~26,27,78
	C~~B~Instantiable, @unchecked Sendable~public~13,3
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~16,8
	C~~B~Instantiable~public~63,35,75
	C~~C~Instantiable~public~2,35
	C~generateMock: true~Root~Instantiable~public~77,35,32,3
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self) public let renamed: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    public static func mock(b: B) -> A { A(b: b) }^^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, c: C, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.c = c^        self.renamed = renamed^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let c: C^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.second = second^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let second: Second^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~57,63,21,79
	C~~B~Instantiable, @unchecked Sendable~public~71,35,24,34
	C~~Root~Instantiable, @unchecked Sendable~public~71,5,37
	C~~Mid~Instantiable, @unchecked Sendable~public~1,17,21
	C~~A~Instantiable~public~32,69
	C~~B~Instantiable~public~13,14,58
	C~~Second~Instantiable~public~14
	C~generateMock: .public~Root~Instantiable~public~5
	C~~Mid~Instantiable~public~16
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: LazilyInstantiated<Box<Int>>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, secondBuilder: Instantiator<Second>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.secondBuilder = secondBuilder^        self.twin = twin^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: Box<Int>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, anyABuilder: ErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~57
	C~~B~Instantiable, @unchecked Sendable~public~63,11,75
	C~~C~Instantiable, @unchecked Sendable~public~23,43
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~77,48
	C~~Mid~Instantiable, @unchecked Sendable~public~6
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~21,46,69
	C~~B~Instantiable, @unchecked Sendable~public~16,3,69
	C~~Mid~Instantiable, @unchecked Sendable~public~18,20,57
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~44,57,63
	C~~B~Instantiable, @unchecked Sendable~public~16,14,42
	C~~Reader~Instantiable, @unchecked Sendable~public~31
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>, cBuilder: SendableInstantiator<C>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.a = a^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~50,51
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~26,69
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~23,45,11,69
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, cBuilder: SendableInstantiator<C>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.second = second^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(bBuilder: Instantiator<B>, leaf: Box<Int>, engine: Engine) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    public static func mock(bBuilder: Instantiator<B>, leaf: Box<Int>, engine: Engine) -> A { A(bBuilder: bBuilder, leaf: leaf, engine: engine) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: Box<Int>^    @Instantiated public let engine: Engine^}
	C~~B~Instantiable~public~27,16,69
	C~generateMock: true~Root~Instantiable~public~41,5
	C~~Mid~Instantiable~public~13,73
	C~~A~Instantiable, @unchecked Sendable~public~8,10
	C~~B~Instantiable, @unchecked Sendable~public~78,12,1
	C~~Mid~Instantiable, @unchecked Sendable~public~6,7,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.bBuilder = bBuilder^    }^^    public static func mock(twin: Instantiator<LeafS>, bBuilder: Instantiator<B>) -> A { A(twin: twin, bBuilder: bBuilder) }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, twin: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.twin = twin^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Received public let twin: Instantiator<LeafS>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	C~generateDependencyTree: true~Mid~Instantiable~public~39,3
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~26
	C~~B~Instantiable~public~71,18,27,20
	C~~C~Instantiable~public~20,45
	C~generateMock: true~Root~Instantiable~public~71,5
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self) public let renamed: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LeafS^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~46,22
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~18,3
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~89
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~6,46
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LeafS, b: SendableLazilyInstantiated<B>, engine: Engine) {^        self.leaf = leaf^        self.b = b^        self.engine = engine^    }^^    public static func mock(leaf: LeafS, b: SendableLazilyInstantiated<B>, engine: Engine) -> A { A(leaf: leaf, b: b, engine: engine) }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	C~~B~Instantiable, @unchecked Sendable~public~9,74,34
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~37,48
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, a: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: B^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(readerBuilder: Instantiator<Reader>, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.readerBuilder = readerBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: any AP, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: any AP^    @Received public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self) public let leaf: LeafS^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf0: LeafS, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf0 = leaf0^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf0: LeafS^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, engine: Engine) {^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, engine: Engine) -> A { A(anyBBuilder: anyBBuilder, readerBuilder: readerBuilder, engine: engine) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	C~~B~Instantiable~public~20,73,69
	C~generateDependencyTree: true~Mid~Instantiable~public~50,3
	C~~Reader~Instantiable~public~14
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~26,64,83
	C~~B~Instantiable~public~13,34
	C~generateMock: true~Root~Instantiable~public~37,5
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~49,9,69
	C~~B~Instantiable, @unchecked Sendable~public~71,60,23,18,3
	C~~Root~Instantiable, @unchecked Sendable~public~71,23,10
	C~~A~Instantiable, @unchecked Sendable~public~18,46
	C~~B~Instantiable, @unchecked Sendable~public~74,16
	C~~C~Instantiable, @unchecked Sendable~public~9,16
	C~~Mid~Instantiable, @unchecked Sendable~public~1,17,3
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,53,3,69
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~13,53,88
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~90
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~48,87
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~13,49,18
	C~~A~Instantiable, @unchecked Sendable~public~49
	C~~B~Instantiable, @unchecked Sendable~public~16,86,69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~85,8,48
	C~~Mid~Instantiable, @unchecked Sendable~public~78,35,32,3
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let reader: Reader^}
	C~~B~Instantiable, @unchecked Sendable~public~71,74,72
	C~~Root~Instantiable, @unchecked Sendable~public~71,48,2
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,2,24
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~91
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92
	C~~Reader~Instantiable, @unchecked Sendable~public~93
	C~~Opener~Instantiable, @unchecked Sendable~public~91,94,95
	C~~Panel~Instantiable, @unchecked Sendable~public~96
	C~~Leaf~Instantiable, @unchecked Sendable~public~
	C~~Provider~Instantiable, @unchecked Sendable~public~24,97
	C~~Reader~Instantiable, @unchecked Sendable~public~93,98
	C~~Opener~Instantiable, @unchecked Sendable~public~91,94
	C~~Panel~Instantiable, @unchecked Sendable~public~99
	C~~Provider~Instantiable, @unchecked Sendable~public~24,95
	C~~Reader~Instantiable, @unchecked Sendable~public~93,94,95
	C~~Opener~Instantiable, @unchecked Sendable~public~91,98
	C~~Provider~Instantiable, @unchecked Sendable~public~24
	C~~Reader~Instantiable, @unchecked Sendable~public~93,94
	C~~Opener~Instantiable, @unchecked Sendable~public~91,100,95
	C~~Panel~Instantiable, @unchecked Sendable~public~101
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,98
	C~~Opener~Instantiable, @unchecked Sendable~public~91,97,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,94
	C~~Reader~Instantiable, @unchecked Sendable~public~93,102
	C~~Opener~Instantiable, @unchecked Sendable~public~91,97
	C~~Panel~Instantiable, @unchecked Sendable~public~103
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,100
	C~~Reader~Instantiable, @unchecked Sendable~public~93,102,95
	C~~Panel~Instantiable, @unchecked Sendable~public~104
	C~~Reader~Instantiable, @unchecked Sendable~public~93,97,95
	C~~Opener~Instantiable, @unchecked Sendable~public~91
	C~~Panel~Instantiable, @unchecked Sendable~public~105
	C~~Provider~Instantiable, @unchecked Sendable~public~24,98
	C~~Panel~Instantiable, @unchecked Sendable~public~102
	C~~Provider~Instantiable, @unchecked Sendable~public~24,100,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,94,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,97,95
	C~~Panel~Instantiable, @unchecked Sendable~public~106
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,98,95
	C~~Reader~Instantiable, @unchecked Sendable~public~93,100
	C~~Opener~Instantiable, @unchecked Sendable~public~91,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,107
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,108
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,109
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,110
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,95
	C~~Panel~Instantiable, @unchecked Sendable~public~111
	C~~Row~Instantiable, @unchecked Sendable~public~102
	C~~Hub~Instantiable, @unchecked Sendable~public~112,92,95
	C~~Reader~Instantiable, @unchecked Sendable~public~113,102
	C~~Opener~Instantiable, @unchecked Sendable~public~114,94
	C~~Opener~Instantiable, @unchecked Sendable~public~115,100
	C~~Opener~Instantiable, @unchecked Sendable~public~116,94
	C~~Opener~Instantiable, @unchecked Sendable~public~117,100
	C~~Provider~Instantiable, @unchecked Sendable~public~93,98
	C~~Provider~Instantiable, @unchecked Sendable~public~114,98
	C~~Hub~Instantiable, @unchecked Sendable~public~24,118,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,119,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,120,95
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~91
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~91
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~91
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, bBuilder: Instantiator<B>, renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.leafMade = leaf()^        self.renamedMade = renamed()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let leafMade: Mark^    public let renamedMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler, AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: @escaping () -> Mark, readerBuilder: Instantiator<Reader>) {^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~63
	C~~Mid~Instantiable, @unchecked Sendable~public~121,32
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: SendableLazilyInstantiated<any AP>, b: SendableLazilyInstantiated<any BP>, leaf: @escaping Handler, readerBuilder: Instantiator<Reader>) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^    @Forwarded public let leaf: Handler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~32
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~33
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: @escaping Handler, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: Handler^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~~A~Instantiable, @unchecked Sendable~public~1
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: Handler?, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Forwarded public let leaf: Handler?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    public let leafMade: Mark^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: B^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: C, aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let c: C^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, leaf: @escaping () -> Mark, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let b: B^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, a: SendableLazilyInstantiated<any AP>, reader: Reader) {^        self.leaf = leaf^        self.a = a^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~10
	C~~B~Instantiable, @unchecked Sendable~public~16
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	C~~A~Instantiable, @unchecked Sendable~public~10
	C~~B~Instantiable, @unchecked Sendable~public~35,24
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: A, b: B, leaf: Handler?) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	C~~A~Instantiable, @unchecked Sendable~public~10,12
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, renamed: (@Sendable () -> Mark)?) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, aBuilder: SendableInstantiator<A>, reader: Reader) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~~A~Instantiable, @unchecked Sendable~public~0,3
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~12,1,3
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping () -> Mark) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~122
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, b: SendableLazilyInstantiated<B>, renamed: Handler?) {^        self.leaf = leaf^        self.b = b^        self.renamed = renamed^        self.leafMade = leaf()^        self.renamedMade = renamed?()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let leafMade: Mark^    public let renamedMade: Mark?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1
	C~~B~Instantiable, @unchecked Sendable~public~60
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: Handler?, reader: Reader) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: Handler?^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler?, AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler?, AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, leaf: @escaping @Sendable () -> Mark, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~~A~Instantiable, @unchecked Sendable~public~46
	C~~B~Instantiable, @unchecked Sendable~public~24
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: (() -> Mark)?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~63,65,11
	C~~C~Instantiable, @unchecked Sendable~public~65
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~65,7
	C~~A~Instantiable~public~26,24
	C~~B~Instantiable~public~13
	S~@Instantiable^public final class Reader: Instantiable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: (() -> Mark)?) {^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (@Sendable () -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: (() -> Mark)?) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~~C~Instantiable, @unchecked Sendable~public~123
	C~~Mid~Instantiable, @unchecked Sendable~public~1,0,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: @escaping Handler, readerBuilder: Instantiator<Reader>, second: Second) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.second = second^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: Handler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	C~~C~Instantiable, @unchecked Sendable~public~124
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping Handler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~125,7
	C~~B~Instantiable, @unchecked Sendable~public~27,1,3
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: @escaping Handler) {^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~125,24,11
	C~~B~Instantiable, @unchecked Sendable~public~60,35,58
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping @Sendable () -> Mark) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    public let leafMade: Mark^}
	C~~A~Instantiable~public~32,3
	C~~B~Instantiable~public~33,16
	S~@Instantiable^public final class Reader: Instantiable {^    public init(leaf: Handler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Handler?, a: A, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: A^    @Instantiated public let b: B^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, leaf: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: (@Sendable () -> Mark)?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~66,32
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: @escaping () -> Mark, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, bBuilder: SendableInstantiator<B>, renamed: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.leafMade = leaf()^        self.renamedMade = renamed?()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let leafMade: Mark^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Handler?) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~33,67
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<Handler?, AnyA>, leaf: Handler?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler?, AnyA>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~68,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: any AP, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: any AP^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, reader: Reader) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~23
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: Handler?, a: any AP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: any AP^    public let leafMade: Mark?^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, a: any AP, b: any BP, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: any AP^    @Instantiated public let b: any BP^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~57
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~16
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: @escaping SendableHandler) {^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: B^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~60,3,58
	C~~C~Instantiable, @unchecked Sendable~public~126
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, aBuilder: Instantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, renamed: @escaping Handler) {^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: any AP, leaf: @escaping Handler, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let a: any AP^    @Forwarded public let leaf: Handler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: @escaping @Sendable () -> Mark) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~70
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~66,32,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark, reader: Reader) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~~B~Instantiable~public~33
	S~@Instantiable^public final class Reader: Instantiable {^    public init(leaf: @escaping () -> Mark) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~13
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: SendableLazilyInstantiated<A>, leaf: (() -> Mark)?, readerBuilder: Instantiator<Reader>) {^        self.a = a^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Handler?, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: Handler?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public init(leaf: (() -> Mark)?, a: any AP, b: any BP) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: any AP^    @Instantiated public let b: any BP^    public let leafMade: Mark?^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~33,35,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: Handler?) {^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~74,67,24
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~68,10
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, leaf: (() -> Mark)?, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: @escaping SendableHandler) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~16,58
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: SendableHandler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~127,32,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: Handler?, renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.renamed = renamed^        self.leafMade = leaf?()^        self.renamedMade = renamed?()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: Handler?^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let leafMade: Mark?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler?, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler?, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, b: B, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(bBuilder: Instantiator<B>, leaf: Handler?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	C~~B~Instantiable~public~20
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Handler?, a: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~~A~Instantiable, @unchecked Sendable~public~32,24
	C~~B~Instantiable, @unchecked Sendable~public~33,13
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, aBuilder: SendableInstantiator<A>, other: A) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    public let leafMade: Mark?^}
	C~~A~Instantiable, @unchecked Sendable~public~0,19
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: @escaping SendableHandler, reader: Reader) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: (@Sendable () -> Mark)?) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: @escaping @Sendable () -> Mark, second: Second) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~122
	C~~C~Instantiable, @unchecked Sendable~public~122
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~16
	C~~A~Instantiable, @unchecked Sendable~public~23
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: SendableHandler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, aBuilder: Instantiator<A>, other: A, reader: Reader) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, a: SendableLazilyInstantiated<any AP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Box<Int>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: ErasedInstantiator<(), AnyA>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let twin: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable~public~26
	C~~B~Instantiable~public~27
	C~isRoot: true~Root~Instantiable~public~2,5
	C~~Mid~Instantiable~public~20,7,43
	C~~A~Instantiable, @unchecked Sendable~public~10,12,30
	C~~Mid~Instantiable, @unchecked Sendable~public~6,46
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~B~Instantiable, @unchecked Sendable~public~19,13
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~9,48
	C~~Mid~Instantiable, @unchecked Sendable~public~6,7,52
	C~~B~Instantiable~public~16,24,42
	C~~Reader~Instantiable~public~72
	C~isRoot: true~Root~Instantiable~public~44,5
	C~~A~Instantiable~public~26,9
	C~~B~Instantiable~public~35,9,3
	C~~Reader~Instantiable~public~52
	C~~Mid~Instantiable~public~16,26,21
	C~~B~Instantiable, @unchecked Sendable~public~63,30
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~13
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~32,2
	C~~B~Instantiable, @unchecked Sendable~public~33,24,75
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,7,77
	C~~B~Instantiable, @unchecked Sendable~public~35,15
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,17
	C~~Mid~Instantiable, @unchecked Sendable~public~6,24
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<LeafS>, b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let twin: LazilyInstantiated<LeafS>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: LazilyInstantiated<LeafS>^}
	C~~A~Instantiable~public~32,18
	C~~B~Instantiable~public~33,3
	C~~Mid~Instantiable~public~16,26,18
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, leaf: LazilyInstantiated<Box<Int>>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~47,24
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~0
	C~~B~Instantiable, @unchecked Sendable~public~19,34
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~37,48
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, leaf: Instantiator<LeafS>, b: B, c: C, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.b = b^        self.c = c^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, twin: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: Instantiator<LeafS>^}
	C~~A~Instantiable, @unchecked Sendable~public~49,60,9
	C~~B~Instantiable, @unchecked Sendable~public~71,1,3
	C~~Mid~Instantiable, @unchecked Sendable~public~35,32
	C~~A~Instantiable, @unchecked Sendable~public~57,63,24
	C~~B~Instantiable, @unchecked Sendable~public~78,35
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~25,29,35
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	C~~A~Instantiable, @unchecked Sendable~public~21,10
	C~~B~Instantiable, @unchecked Sendable~public~71,12,16
	C~~C~Instantiable, @unchecked Sendable~public~16,64
	C~~Mid~Instantiable, @unchecked Sendable~public~1,17
	C~~A~Instantiable, @unchecked Sendable~public~16
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~~B~Instantiable, @unchecked Sendable~public~1,3,58
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~20,57
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable~public~18,26
	C~~B~Instantiable~public~27,35,24
	C~~Reader~Instantiable~public~80
	C~isRoot: true~Root~Instantiable~public~5
	C~~B~Instantiable, @unchecked Sendable~public~63,23,8
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~16,26,3
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable, @unchecked Sendable~public~32,21
	C~~B~Instantiable, @unchecked Sendable~public~33,22,34
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~48,37
	C~~Mid~Instantiable, @unchecked Sendable~public~13
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~32,43
	C~~B~Instantiable, @unchecked Sendable~public~33,23
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, reader: Reader, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let reader: Reader^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.twin = twin^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^}
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~33,1,24
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self) public let leaf: LeafS^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, b: B, leaf0: LazilyInstantiated<LeafS>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf0 = leaf0^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Instantiated public let leaf0: LazilyInstantiated<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated public let reader: Reader^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf0: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf0 = leaf0^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf0: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Box<Int>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~B~Instantiable, @unchecked Sendable~public~63,41
	C~~C~Instantiable, @unchecked Sendable~public~16,78,72
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~1,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, b: SendableLazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.second = second^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self) public let renamed: Instantiator<LeafS>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, leaf: LazilyInstantiated<LeafS>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	C~isRoot: true~Root~Instantiable~public~29,5
	C~~Mid~Instantiable~public~25,13
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: Instantiator<Box<Int>>?, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^}
	C~~A~Instantiable, @unchecked Sendable~public~37,21,10
	C~~B~Instantiable, @unchecked Sendable~public~3,34
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, readerBuilder: Instantiator<Reader>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: LazilyInstantiated<Box<Int>>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.renamed = renamed^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~49
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~60,35,31
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, leaf: Box<Int>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let leaf: Box<Int>^    @Received public let twin: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.twin = twin^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let twin: Box<Int>^}
	C~generateDependencyTree: true~Mid~Instantiable~public~39,40,2
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32,33
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~20,3,75
	C~~C~Instantiable~public~20,43
	C~isRoot: true~Root~Instantiable~public~5,77
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable, @unchecked Sendable~public~78,32
	C~~B~Instantiable, @unchecked Sendable~public~33,24
	C~~Reader~Instantiable, @unchecked Sendable~public~76
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,18,80
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~20,7
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Received public let leaf: LeafS^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, a: LazilyInstantiated<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.second = second^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: C, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: C^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~~B~Instantiable~public~18,27,13
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let twin: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~47,128
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~63,1,24,45
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~32,14
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~33,16
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	C~~B~Instantiable~public~35,58,75
	C~isRoot: true~Root~Instantiable~public~77,2,5
	C~~Mid~Instantiable~public~13,4
	C~~Mid~Instantiable, @unchecked Sendable~public~1,17,24
	C~~B~Instantiable~public~63,3
	C~isRoot: true~Root~Instantiable~public~21,5
	C~~Mid~Instantiable~public~21,20
	C~~B~Instantiable~public~9,27,24,61
	C~isRoot: true~Root~Instantiable~public~59,5
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~16,24
	C~~Mid~Instantiable, @unchecked Sendable~public~127,7
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(a: A, leaf: (@Sendable () -> Mark)?) {^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~46,74
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, aBuilder: Instantiator<A>, other: A) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, renamed: (() -> Mark)?) {^        self.anyBBuilder = anyBBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~12,20
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, a: SendableLazilyInstantiated<A>) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: SendableLazilyInstantiated<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,0,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~46,24
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: Handler?, anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	C~~B~Instantiable~public~67,58
	S~@Instantiable^public final class Reader: Instantiable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable {^    public init(leaf: Handler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable~public~5
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: LazilyInstantiated<A>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	C~~C~Instantiable, @unchecked Sendable~public~125
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: B, leaf: (() -> Mark)?) {^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: B^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: C, aBuilder: Instantiator<A>, reader: Reader, renamed: (() -> Mark)?) {^        self.c = c^        self.aBuilder = aBuilder^        self.reader = reader^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let c: C^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable~public~48
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, engine: Engine) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~65,10
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, b: LazilyInstantiated<B>, c: LazilyInstantiated<C>) {^        self.leaf = leaf^        self.b = b^        self.c = c^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~68,24,69
	C~~C~Instantiable, @unchecked Sendable~public~68
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,0
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: @escaping Handler, b: B) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: B^    public let leafMade: Mark^}
	C~~B~Instantiable~public~124
	C~generateDependencyTree: true~Root~Instantiable~public~16,26,24
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, b: SendableLazilyInstantiated<B>, deep: Deep) {^        self.leaf = leaf^        self.b = b^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~74,3
	C~~Mid~Instantiable, @unchecked Sendable~public~16
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: Handler?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: Handler?, reader: Reader) {^        self.b = b^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: Handler?^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~16,26
	C~~B~Instantiable, @unchecked Sendable~public~19,3
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, renamed: (() -> Mark)?) {^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, b: B, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: B^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, leaf: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: @escaping Handler) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>, aBuilder: Instantiator<A>, leaf: Handler?) {^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~125,10
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: @escaping @Sendable () -> Mark, renamed: (@Sendable () -> Mark)?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.renamed = renamed^        self.leafMade = leaf()^        self.renamedMade = renamed?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: @Sendable () -> Mark^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let leafMade: Mark^    public let renamedMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~66,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, b: B, deep: Deep) {^        self.leaf = leaf^        self.b = b^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: B^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~125,10,24
	C~~B~Instantiable, @unchecked Sendable~public~12,3
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, a: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~122,3
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~121,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~124
	C~~Mid~Instantiable, @unchecked Sendable~public~1
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: @escaping () -> Mark, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, b: SendableLazilyInstantiated<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~67,7
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: Handler?, b: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: LazilyInstantiated<C>, leaf: Handler?) {^        self.c = c^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	C~~C~Instantiable~public~67
	C~~Mid~Instantiable~public~67,32
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~0
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>, renamed: @escaping () -> Mark) {^        self.cBuilder = cBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, b: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~126
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyBBuilder: SendableErasedInstantiator<(), AnyB>, renamed: (() -> Mark)?) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.renamed = renamed^        self.leafMade = leaf?()^        self.renamedMade = renamed?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let leafMade: Mark?^    public let renamedMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~12,16
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~65,10
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>, leaf: (() -> Mark)?) {^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~0,3
	C~~B~Instantiable, @unchecked Sendable~public~19,20
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, a: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.c = c^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: @escaping () -> Mark, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, leaf: @escaping () -> Mark, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Received public let leaf: () -> Mark^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, a: A, b: B, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, bBuilder: SendableInstantiator<B>, renamed: Handler?) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.leafMade = leaf?()^        self.renamedMade = renamed?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let leafMade: Mark?^    public let renamedMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~19,16
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, leaf: Handler?, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Forwarded public let leaf: Handler?^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, renamed: Handler?) {^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, second: Second) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.second = second^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: B^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let c: C^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: A^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, leaf: @escaping @Sendable () -> Mark, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Received public let leaf: @Sendable () -> Mark^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~126
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~126
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, leaf: @escaping () -> Mark) {^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.c = c^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, a: A, second: Second) {^        self.leaf = leaf^        self.a = a^        self.second = second^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: A^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: @escaping SendableHandler, readerBuilder: Instantiator<Reader>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	C~~B~Instantiable~public~3
	S~@Instantiable^public final class Reader: Instantiable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: @escaping Handler, anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<SendableHandler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<SendableHandler, AnyA>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<SendableHandler, AnyA>^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping SendableHandler) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, leaf: SendableHandler?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~35
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, a: SendableLazilyInstantiated<A>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.a = a^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: @escaping () -> Mark, b: B) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let b: B^    public let leafMade: Mark^}
	C~~B~Instantiable~public~24
	C~generateDependencyTree: true~Root~Instantiable~public~121,32
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: @escaping () -> Mark) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~19,1
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, renamed: (() -> Mark)?) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping SendableHandler, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: SendableHandler^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: (() -> Mark)?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~1,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, renamed: Handler?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated public let a: A^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    @Instantiated public let engine: Engine^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>^}
	C~~A~Instantiable~public~49
	C~~B~Instantiable~public~60,16,58
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: @escaping () -> Mark, aBuilder: Instantiator<A>, other: A, reader: Reader) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: (() -> Mark)?, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	C~~A~Instantiable, @unchecked Sendable~public~32
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, leaf: @escaping @Sendable () -> Mark) {^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, bBuilder: Instantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable, @unchecked Sendable~public~0,3,69
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~16,17
	C~generateDependencyTree: true~A~Instantiable~public~32,21
	C~~B~Instantiable~public~35,52,34
	C~isRoot: true~Root~Instantiable~public~48,37
	C~~A~Instantiable~public~57,129,69
	C~~B~Instantiable~public~
	C~generateDependencyTree: true~Root~Instantiable~public~35
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: LeafS, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let twin: LeafS^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, a: A, readerBuilder: Instantiator<Reader>, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let twin: LeafS^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~9,0,19,24
	C~~Second~Instantiable, @unchecked Sendable~public~64
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,11
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let engine: Engine^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~0,19
	C~~B~Instantiable, @unchecked Sendable~public~13,24
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~21,5
	C~~Mid~Instantiable, @unchecked Sendable~public~1,17,52
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	C~~A~Instantiable~public~32,33
	C~generateDependencyTree: true~Root~Instantiable~public~35,32,9,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~49,78
	C~~B~Instantiable, @unchecked Sendable~public~60,78
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,2
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: LazilyInstantiated<Box<Int>>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, renamed: Box<Int>?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~41,48
	C~~Mid~Instantiable, @unchecked Sendable~public~6,81
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<LeafS>, leaf: LazilyInstantiated<LeafS>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let twin: LazilyInstantiated<LeafS>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, readerBuilder: Instantiator<Reader>, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: Box<Int>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.midBuilder = midBuilder^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	C~generateDependencyTree: true~A~Instantiable~public~32,33
	C~~B~Instantiable~public~16,24
	C~isRoot: true~Root~Instantiable~public~5,9
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received public let leaf: Instantiator<LeafS>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, c: C, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, renamed: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true) public let renamed: Instantiator<Box<Int>>?^}
	C~~Mid~Instantiable~public~35,24
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf0: Box<Int>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf0 = leaf0^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf0: Box<Int>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: C, twin: LazilyInstantiated<LeafS>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Received public let twin: LazilyInstantiated<LeafS>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<LeafS>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: LazilyInstantiated<LeafS>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~37,46
	C~~A~Instantiable, @unchecked Sendable~public~32,33
	C~~B~Instantiable, @unchecked Sendable~public~21,20
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~1,17,24
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, aBuilder: Instantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable, @unchecked Sendable~public~0,69
	C~~B~Instantiable, @unchecked Sendable~public~19,24
	C~~A~Instantiable~public~59,32,33
	C~~B~Instantiable~public~20,24,61,69
	C~~B~Instantiable, @unchecked Sendable~public~3
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, c: C, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable, @unchecked Sendable~public~46,11
	C~~B~Instantiable, @unchecked Sendable~public~74,23,43
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Box<Int>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~77,0
	C~~B~Instantiable, @unchecked Sendable~public~13,24,75
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~13,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~46,14
	C~~B~Instantiable, @unchecked Sendable~public~74,35
	C~generateDependencyTree: true~A~Instantiable~public~26,27,24
	C~~B~Instantiable~public~16
	C~isRoot: true~Root~Instantiable~public~20,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~8,26,27
	C~generateDependencyTree: true~A~Instantiable~public~26,27
	C~~B~Instantiable~public~16,88
	C~isRoot: true~Root~Instantiable~public~87,5
	C~~Mid~Instantiable~public~20,57,3
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, anyCBuilder: ErasedInstantiator<(), AnyC>, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyCBuilder = anyCBuilder^        self.twin = twin^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, mid: Mid, leaf: LazilyInstantiated<LeafS>, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.mid = mid^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let token: Token^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received public let leaf: LeafS^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self) public let leaf: LeafS^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf0: LazilyInstantiated<LeafS>, aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf0 = leaf0^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf0: LazilyInstantiated<LeafS>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, leaf: LeafS, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.mid = mid^    }^^    @Instantiated public let token: Token^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self, onlyIfAvailable: true) public let renamed: Instantiator<LeafS>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~B~Instantiable, @unchecked Sendable~public~19,73
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~20,57
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.renamed = renamed^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~87,49
	C~~B~Instantiable, @unchecked Sendable~public~60,88
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~18,48
	C~~Mid~Instantiable, @unchecked Sendable~public~23,14
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<Box<Int>>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, leaf: Box<Int>, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: ErasedInstantiator<(), AnyA>, twin: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let twin: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable~public~32,18,130
	C~~C~Instantiable~public~13,18
	C~generateDependencyTree: true~Root~Instantiable~public~13
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Instantiator<Box<Int>>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(reader: Reader, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated public let reader: Reader^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~18,46
	C~~B~Instantiable, @unchecked Sendable~public~9,74,35
	C~~Mid~Instantiable, @unchecked Sendable~public~35,3
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, leaf: LazilyInstantiated<LeafS>, readerBuilder: Instantiator<Reader>, renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.renamed = renamed^    }^^    @Instantiated public let b: B^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^    }^^    @Received public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.c = c^    }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~18,46,69
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~23,24
	C~~A~Instantiable, @unchecked Sendable~public~10,24
	C~~B~Instantiable, @unchecked Sendable~public~12,20,53
	C~~Mid~Instantiable, @unchecked Sendable~public~13,9
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~41,57
	C~~B~Instantiable, @unchecked Sendable~public~63,23,3
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let b: B^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, aBuilder: Instantiator<A>, renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~21,32,3
	C~~B~Instantiable, @unchecked Sendable~public~33,13,34
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~~B~Instantiable~public~27,16
	C~isRoot: true~Root~Instantiable~public~2,48
	C~~Mid~Instantiable~public~20,57,72
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~41,0,11
	C~~Mid~Instantiable, @unchecked Sendable~public~35,32,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~57,87
	C~~B~Instantiable, @unchecked Sendable~public~88
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~5,18
	C~~Mid~Instantiable, @unchecked Sendable~public~23,7,53,3
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	C~~A~Instantiable, @unchecked Sendable~public~37,0,83
	C~~B~Instantiable, @unchecked Sendable~public~71,1,3,34
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~71,21,5
	C~~Mid~Instantiable, @unchecked Sendable~public~21,23,7
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~10,78
	C~~B~Instantiable, @unchecked Sendable~public~12,28
	C~~Mid~Instantiable, @unchecked Sendable~public~16,2
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let a: A^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~10,24
	C~~Mid~Instantiable, @unchecked Sendable~public~25,84,16
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	C~~B~Instantiable, @unchecked Sendable~public~9,35
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~6,3
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~26,41,3,44
	C~~B~Instantiable, @unchecked Sendable~public~27,42
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17
	C~~A~Instantiable, @unchecked Sendable~public~0,21
	C~~B~Instantiable, @unchecked Sendable~public~71,16,69
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~71,5
	C~generateDependencyTree: true~A~Instantiable~public~37,26
	C~~B~Instantiable~public~34
	C~~Mid~Instantiable~public~20,3
	C~~A~Instantiable, @unchecked Sendable~public~10,12,83
	C~~C~Instantiable, @unchecked Sendable~public~2,16
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~46,74,22
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~5,9
	C~~Mid~Instantiable, @unchecked Sendable~public~6,9
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, leaf: SendableLazilyInstantiated<LeafS>?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~32,9,24,37
	C~~B~Instantiable, @unchecked Sendable~public~33,13,9,58,34
	C~~Mid~Instantiable, @unchecked Sendable~public~23,7,21
	C~~Mid~Instantiable, @unchecked Sendable~public~20,57,2,3
	C~~B~Instantiable, @unchecked Sendable~public~2,20,75
	C~~C~Instantiable, @unchecked Sendable~public~2,20
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~77,1,0,3
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~57,63
	C~~B~Instantiable, @unchecked Sendable~public~35,8,129
	C~~C~Instantiable, @unchecked Sendable~public~35,2
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~B~Instantiable~public~71,16,45
	C~isRoot: true~Root~Instantiable~public~71,5
	C~~Mid~Instantiable~public~9,35,7
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: Instantiator<LeafS>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: Instantiator<LeafS>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Instantiator<LeafS>^}
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~2,32,3
	C~~B~Instantiable, @unchecked Sendable~public~78,33,75
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~77,20
	C~generateDependencyTree: true~A~Instantiable, @unchecked Sendable~public~57,2,77
	C~~B~Instantiable, @unchecked Sendable~public~63,75
	S~@Instantiable(generateDependencyTree: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~10,83
	C~~B~Instantiable, @unchecked Sendable~public~20,3
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, b: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, renamed: Handler?) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.deep = deep^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, deep: Deep) -> A { A(anyBBuilder: anyBBuilder, reader: reader, deep: deep) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: A^    @Instantiated public let b: B^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: @escaping @Sendable () -> Mark, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: @Sendable () -> Mark^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~0,24
	C~~B~Instantiable, @unchecked Sendable~public~19,13,11
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: (@Sendable () -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~35
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~49,69
	C~~B~Instantiable, @unchecked Sendable~public~23,24
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, a: A, b: B) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: A^    @Instantiated public let b: B^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: B^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	C~~B~Instantiable, @unchecked Sendable~public~12,35
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, renamed: (@Sendable () -> Mark)?) {^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping @Sendable () -> Mark) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf()^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark, deep: Deep) -> A { A(anyBBuilder: anyBBuilder, leaf: leaf, deep: deep) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: B) {^        self.b = b^    }^^    public static func mock(b: B) -> A { A(b: b) }^^    @Instantiated public let b: B^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~6,7
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: (() -> Mark)?, deep: Deep) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let deep: Deep^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~16,3
	C~~Mid~Instantiable, @unchecked Sendable~public~123
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, b: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(c: SendableLazilyInstantiated<C>, leaf: @escaping () -> Mark) {^        self.c = c^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~0,83
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>, a: A, leaf: @escaping () -> Mark) {^        self.cBuilder = cBuilder^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let a: A^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~35,7
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, renamed: Handler?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated public let b: B^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    @Instantiated public let engine: Engine^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~0,3,69
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: (() -> Mark)?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~19,23
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: (() -> Mark)?) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~20,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, deep: Deep) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,12,69
	C~~B~Instantiable, @unchecked Sendable~public~13,69
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, a: SendableLazilyInstantiated<any AP>, b: SendableLazilyInstantiated<any BP>, reader: Reader) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~12
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: Handler?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: @escaping SendableHandler, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) -> A { A(anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	C~~B~Instantiable, @unchecked Sendable~public~16,24,69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~6,46
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, renamed: Handler?) {^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, readerBuilder: Instantiator<Reader>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self) public let renamed: @Sendable () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, anyBBuilder: ErasedInstantiator<(), AnyB>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.engine = engine^        self.leafMade = leaf?()^    }^^    public static func mock(leaf: (() -> Mark)?, anyBBuilder: ErasedInstantiator<(), AnyB>, engine: Engine) -> A { A(leaf: leaf, anyBBuilder: anyBBuilder, engine: engine) }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~10,69
	C~~B~Instantiable, @unchecked Sendable~public~13,3,69
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: @escaping @Sendable () -> Mark) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leafMade = leaf()^    }^^    public static func mock(leaf: @escaping @Sendable () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) -> A { A(leaf: leaf, anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder) }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    public let leafMade: Mark^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping @Sendable () -> Mark) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~66,7
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: Handler?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Received public let leaf: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, leaf: Handler?, renamed: Handler?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.renamed = renamed^        self.engine = engine^        self.leafMade = leaf?()^        self.renamedMade = renamed?()^    }^^    @Instantiated public let b: B^    @Forwarded public let leaf: Handler?^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler?, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: Handler?, engine: Engine) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping Handler, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~46,69
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: Handler?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler?, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler?, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>) {^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>) -> A { A(anyBBuilder: anyBBuilder, readerBuilder: readerBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: Handler?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~20,57
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, b: LazilyInstantiated<B>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, engine: Engine) {^        self.b = b^        self.engine = engine^    }^^    public static func mock(b: SendableLazilyInstantiated<B>, engine: Engine) -> A { A(b: b, engine: engine) }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, leaf: @escaping Handler, readerBuilder: Instantiator<Reader>) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: Handler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~~A~Instantiable~public~57,83
	C~~B~Instantiable~public~63,16
	C~~Mid~Instantiable~public~16,17,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: @escaping Handler, renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.renamed = renamed^        self.leafMade = leaf()^        self.renamedMade = renamed?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: Handler^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let leafMade: Mark^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: ErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<Handler, AnyA>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<Handler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~32,3
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: SendableHandler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: @escaping SendableHandler, readerBuilder: Instantiator<Reader>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~16
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, b: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(c: LazilyInstantiated<C>, leaf: @escaping () -> Mark) {^        self.c = c^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>, renamed: (() -> Mark)?) {^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<() -> Mark, AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: Handler?, readerBuilder: Instantiator<Reader>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: Handler?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, b: B) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let b: B^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~60,16
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: @escaping @Sendable () -> Mark) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~70,10
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: @escaping SendableHandler, readerBuilder: Instantiator<Reader>, deep: Deep) {^        self.b = b^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	C~~A~Instantiable, @unchecked Sendable~public~26,27
	C~~Mid~Instantiable, @unchecked Sendable~public~13,7,3
	C~~A~Instantiable, @unchecked Sendable~public~32,69
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: LazilyInstantiated<A>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~B~Instantiable, @unchecked Sendable~public~12,24
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~13,49
	C~generateMock: true~A~Instantiable~public~57,63
	C~~B~Instantiable~public~35
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, bBuilder: Instantiator<B>, engine: Engine) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~27,67
	C~~Mid~Instantiable, @unchecked Sendable~public~68,10,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, b: SendableLazilyInstantiated<B>, renamed: @escaping SendableHandler, engine: Engine) {^        self.leaf = leaf^        self.b = b^        self.renamed = renamed^        self.engine = engine^        self.leafMade = leaf()^        self.renamedMade = renamed()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let engine: Engine^    public let leafMade: Mark^    public let renamedMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~126,69
	C~~Mid~Instantiable, @unchecked Sendable~public~126,10
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~20,57,24
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.second = second^    }^^    @Instantiated public let a: A^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Handler?, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, b: LazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, leaf: @escaping Handler) {^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~16,11,69
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>) {^        self.b = b^    }^^    public static func mock(b: SendableLazilyInstantiated<B>) -> A { A(b: b) }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, b: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~74,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: B, readerBuilder: Instantiator<Reader>, engine: Engine) {^        self.b = b^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    public static func mock(b: B, readerBuilder: Instantiator<Reader>, engine: Engine) -> A { A(b: b, readerBuilder: readerBuilder, engine: engine) }^^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping @Sendable () -> Mark) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self) public let renamed: @Sendable () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping @Sendable () -> Mark) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: @escaping @Sendable () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, bBuilder: SendableInstantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~26,27
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping Handler) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (@Sendable () -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	C~~A~Instantiable, @unchecked Sendable~public~26,24
	C~~Mid~Instantiable, @unchecked Sendable~public~23,7
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: Handler?, b: B, c: C) {^        self.leaf = leaf^        self.b = b^        self.c = c^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated public let b: B^    @Instantiated public let c: C^    public let leafMade: Mark?^}
	C~~B~Instantiable~public~67,3
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, bBuilder: SendableInstantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: (() -> Mark)?) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark?^}
	C~~A~Instantiable, @unchecked Sendable~public~46,74
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, aBuilder: SendableInstantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: SendableLazilyInstantiated<A>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: (() -> Mark)?) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~35
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: (() -> Mark)?, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, engine: Engine) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.engine = engine^        self.leafMade = leaf?()^    }^^    public static func mock(leaf: (() -> Mark)?, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, engine: Engine) -> A { A(leaf: leaf, bBuilder: bBuilder, cBuilder: cBuilder, engine: engine) }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	C~~B~Instantiable~public~16,3
	C~~Mid~Instantiable~public~123,32
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, leaf: (@Sendable () -> Mark)?) {^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~57,83
	C~~B~Instantiable, @unchecked Sendable~public~1,24
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping @Sendable () -> Mark, a: any AP, b: any BP) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let a: any AP^    @Instantiated public let b: any BP^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~10,24,69
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~12,20,69
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, renamed: @escaping @Sendable () -> Mark) {^        self.a = a^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self) public let renamed: @Sendable () -> Mark^    public let renamedMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,83
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: A, leaf: @escaping () -> Mark) {^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~13
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: @escaping () -> Mark, engine: Engine) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~69
	C~~Root~Instantiable, @unchecked Sendable~public~1,0,3
	C~~Mid~Instantiable, @unchecked Sendable~public~20,7,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    public static func mock(bBuilder: Instantiator<B>, leaf: @escaping SendableHandler) -> A { A(bBuilder: bBuilder, leaf: leaf) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>) -> A { A(anyBBuilder: anyBBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: @escaping Handler, a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable~public~32,24,83
	C~generateMock: .public~B~Instantiable~public~13
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public init(renamed: @escaping () -> Mark) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self) public let renamed: () -> Mark^    public let renamedMade: Mark^}
	C~generateMock: .public~Deep~Instantiable~public~69
	C~generateMock: .public~Root~Instantiable~public~48
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public init(leaf: @escaping () -> Mark, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, renamed: (@Sendable () -> Mark)?) {^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: (@Sendable () -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, leaf: @escaping @Sendable () -> Mark) {^        self.a = a^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: @Sendable () -> Mark^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~12,20,58
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~20
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, a: LazilyInstantiated<A>, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.a = a^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<any AP>, b: SendableLazilyInstantiated<any BP>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (@Sendable () -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (@Sendable () -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: LazilyInstantiated<B>, renamed: Handler?, deep: Deep) {^        self.b = b^        self.renamed = renamed^        self.deep = deep^        self.renamedMade = renamed?()^    }^^    public static func mock(b: LazilyInstantiated<B>, renamed: Handler?, deep: Deep) -> A { A(b: b, renamed: renamed, deep: deep) }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    @Instantiated public let deep: Deep^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: LazilyInstantiated<C>, anyABuilder: ErasedInstantiator<(), AnyA>, renamed: Handler?) {^        self.c = c^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Handler?, anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: Handler?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~generateMock: .public~A~Instantiable~public~32,33
	S~@Instantiable^public final class C: Instantiable {^    public init(aBuilder: Instantiator<A>, renamed: Handler?) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, renamed: Handler?) {^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self) public let renamed: Handler?^    public let renamedMade: Mark?^}
	C~~B~Instantiable, @unchecked Sendable~public~27,1
	C~~Mid~Instantiable, @unchecked Sendable~public~20,57,3
	C~~A~Instantiable~public~32,11
	C~~B~Instantiable~public~20,69
	S~@Instantiable^public final class Second: Instantiable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: @escaping () -> Mark, a: A, otherBuilder: Instantiator<A>, reader: Reader) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: LazilyInstantiated<B>, leaf: @escaping Handler) {^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: @escaping SendableHandler, deep: Deep) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let deep: Deep^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~127
	C~~C~Instantiable, @unchecked Sendable~public~127
	C~~Root~Instantiable, @unchecked Sendable~public~126,7,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Handler?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received public let leaf: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: @escaping Handler, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Received public let leaf: Handler^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, leaf: @escaping Handler) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.deep = deep^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, engine: Engine) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, c: C, leaf: @escaping Handler, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Forwarded public let leaf: Handler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(renamed: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, a: SendableLazilyInstantiated<any AP>) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~57,63
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: @escaping () -> Mark, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received public let leaf: () -> Mark^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~47,3
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~0,69
	C~~B~Instantiable, @unchecked Sendable~public~19,1,69
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, b: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public init(c: SendableLazilyInstantiated<C>, renamed: SendableHandler?, engine: Engine) {^        self.c = c^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    @Instantiated public let engine: Engine^    public let renamedMade: Mark?^}
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~126,7
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, b: B, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.second = second^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: B^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: ErasedInstantiator<SendableHandler, AnyA>, renamed: @escaping SendableHandler, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed()^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<SendableHandler, AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let engine: Engine^    public let renamedMade: Mark^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<SendableHandler, AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>, renamed: (@Sendable () -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<@Sendable () -> Mark, AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Mark).self, onlyIfAvailable: true) public let renamed: (@Sendable () -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>) -> A { A(anyBBuilder: anyBBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~~A~Instantiable, @unchecked Sendable~public~26,27,24,69
	C~~B~Instantiable, @unchecked Sendable~public~23,69
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(b: B, c: C, leaf: (() -> Mark)?) {^        self.b = b^        self.c = c^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~35
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: SendableHandler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: @escaping @Sendable () -> Mark, second: Second) {^        self.b = b^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let second: Second^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~63,70,3
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~66,32
	C~~B~Instantiable, @unchecked Sendable~public~63,1
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping Handler) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	C~~Mid~Instantiable, @unchecked Sendable~public~35,7,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping () -> Mark, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<() -> Mark, AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<() -> Mark, AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~49,69
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, renamed: Handler?) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler?.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~13,49
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: SendableLazilyInstantiated<any AP>, b: SendableLazilyInstantiated<any BP>, leaf: (() -> Mark)?) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~63,3
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: A, leaf: Handler?, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf?()^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: A^    @Received public let leaf: Handler?^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    public static func mock(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler) -> A { A(anyABuilder: anyABuilder, leaf: leaf) }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping @Sendable () -> Mark, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: @Sendable () -> Mark^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,24
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, renamed: (() -> Mark)?) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, leaf: @escaping () -> Mark) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable~public~49,11
	C~generateMock: .public~B~Instantiable~public~
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public init(leaf: @escaping () -> Mark, a: A, b: B, readerBuilder: Instantiator<Reader>) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: B^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~32,24,11
	C~~B~Instantiable, @unchecked Sendable~public~33,20
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(leaf: (() -> Mark)?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, reader: Reader, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping () -> Mark, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,69
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: (() -> Mark)?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: @escaping SendableHandler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Handler?, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.second = second^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received public let leaf: Handler?^    @Instantiated public let second: Second^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Handler?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: @escaping Handler, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received public let leaf: Handler^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: A^    @Instantiated public let b: B^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: @escaping SendableHandler, a: any AP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: any AP^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: SendableHandler?, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    @Instantiated public let deep: Deep^    public let leafMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, a: any AP, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.reader = reader^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: any AP^    @Instantiated public let reader: Reader^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(b: B, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let b: B^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>, leaf: @escaping () -> Mark) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let leaf: () -> Mark^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~20
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping Handler, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.second = second^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let leaf: Handler^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: (() -> Mark)?, deep: Deep) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.deep = deep^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    @Instantiated public let deep: Deep^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping () -> Mark, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: () -> Mark^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~generateMock: true~A~Instantiable~public~49
	C~~B~Instantiable~public~60,24,11
	S~@Instantiable^public final class Mid: Instantiable {^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, leaf: @escaping () -> Mark) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Forwarded public let leaf: () -> Mark^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, b: B) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: B^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~3,69
	C~~Mid~Instantiable, @unchecked Sendable~public~127
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(() -> Mark)?, AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: (() -> Mark)?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: A, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.engine = engine^    }^^    @Instantiated public let a: A^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: (() -> Mark)?, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf?()^    }^^    @Forwarded public let leaf: (() -> Mark)?^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark?^}
	C~~A~Instantiable, @unchecked Sendable~public~10,3,83
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, deep: Deep) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    public static func mock(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, deep: Deep) -> A { A(bBuilder: bBuilder, cBuilder: cBuilder, deep: deep) }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let deep: Deep^}
	C~~Mid~Instantiable, @unchecked Sendable~public~20,57,24,11
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, reader: Reader) {^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    public static func mock(bBuilder: Instantiator<B>, reader: Reader) -> A { A(bBuilder: bBuilder, reader: reader) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (() -> Mark).self, onlyIfAvailable: true) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, renamed: @escaping Handler, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Instantiated public let a: A^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, renamed: (() -> Mark)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    public static func mock(bBuilder: SendableInstantiator<B>, renamed: (() -> Mark)?) -> A { A(bBuilder: bBuilder, renamed: renamed) }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((() -> Mark)?).self) public let renamed: (() -> Mark)?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(bBuilder: Instantiator<B>, leaf: Handler?, engine: Engine) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf?()^    }^^    public static func mock(bBuilder: Instantiator<B>, leaf: Handler?, engine: Engine) -> A { A(bBuilder: bBuilder, leaf: leaf, engine: engine) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    @Instantiated public let engine: Engine^    public let leafMade: Mark?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26
	C~~B~Instantiable, @unchecked Sendable~public~27,20
	C~generateMock: true~A~Instantiable~public~32
	C~~B~Instantiable~public~33,35
	C~~C~Instantiable~public~35,4
	C~~Root~Instantiable~public~48,8
	C~~Mid~Instantiable~public~13
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,3,130
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~33,13
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~52
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,17
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~50,51,11
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~87,26
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~27,1,24,88
	C~generateMock: .public~A~Instantiable~public~26
	C~generateMock: .public~B~Instantiable~public~27,42
	C~generateMock: .public~C~Instantiable~public~13
	C~generateMock: .public~Reader~Instantiable~public~81
	C~generateMock: .public~Root~Instantiable~public~44,5
	C~generateMock: .public~Mid~Instantiable~public~20,57,24
	C~generateMock: .public~A~Instantiable~public~32,33,9
	C~~B~Instantiable~public~20,88
	C~~Reader~Instantiable~public~45
	C~generateMock: true~Root~Instantiable~public~5,87
	C~~Mid~Instantiable~public~13,49,18,3
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	C~~B~Instantiable, @unchecked Sendable~public~23,43,58
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~20,7
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: (any AbsentP)?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, secondBuilder: Instantiator<Second>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.secondBuilder = secondBuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~A~Instantiable, @unchecked Sendable~public~49,60,2,24,77
	C~~B~Instantiable, @unchecked Sendable~public~71,1,75
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~71,1
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, readerBuilder: Instantiator<Reader>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^        self.deep = deep^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let deep: Deep^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self) public let renamed: Instantiator<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class Deep: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	C~~A~Instantiable, @unchecked Sendable~public~46,9
	C~~C~Instantiable, @unchecked Sendable~public~23,9
	C~~Mid~Instantiable, @unchecked Sendable~public~6,3
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, leaf: LeafS, cBuilder: SendableInstantiator<C>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: LeafS^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, b: SendableLazilyInstantiated<B>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.deep = deep^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, a: LazilyInstantiated<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<Box<Int>>, leaf: LazilyInstantiated<Box<Int>>, b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.b = b^        self.c = c^        self.renamed = renamed^    }^^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^    @Instantiated public let leaf: Instantiator<LeafS>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: Instantiator<LeafS>^}
	C~generateMock: .public~A~Instantiable~public~49
	C~generateMock: .public~B~Instantiable~public~35,64
	C~generateMock: .public~Reader~Instantiable~public~52
	C~generateMock: .public~Mid~Instantiable~public~20,7,24
	C~generateMock: true~Root~Instantiable~public~2,48
	C~~Mid~Instantiable~public~13,7,28
	C~~B~Instantiable, @unchecked Sendable~public~33,20,69
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,15
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	C~~A~Instantiable, @unchecked Sendable~public~26,41,3,69
	C~~B~Instantiable, @unchecked Sendable~public~71,20,69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~71,48
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: LeafS, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let leaf: LeafS^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.renamed = renamed^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	C~~C~Instantiable, @unchecked Sendable~public~23,79
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    public static func mock(b: LazilyInstantiated<B>, leaf: Instantiator<LeafS>) -> A { A(b: b, leaf: leaf) }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: Instantiator<LeafS>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let leaf: Box<Int>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, aBuilder: SendableInstantiator<A>, other: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, aBuilder: SendableInstantiator<A>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    public static func mock(bBuilder: Instantiator<B>, readerBuilder: Instantiator<Reader>) -> A { A(bBuilder: bBuilder, readerBuilder: readerBuilder) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~B~Instantiable~public~27,11
	C~~Second~Instantiable~public~28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,26,73
	C~~B~Instantiable, @unchecked Sendable~public~27,13,42
	C~~B~Instantiable, @unchecked Sendable~public~12,1
	C~~C~Instantiable, @unchecked Sendable~public~1,64
	C~~Mid~Instantiable, @unchecked Sendable~public~1,9
	C~~A~Instantiable, @unchecked Sendable~public~25,10
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~29,5
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~2,0,69
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^    }^^    @Received public let twin: Instantiator<LeafS>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, twin: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let twin: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let mid: Mid^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, aBuilder: Instantiator<A>, second: Second, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.second = second^        self.twin = twin^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let second: Second^    @Received public let twin: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,27,9,24,59
	C~~B~Instantiable, @unchecked Sendable~public~23,61
	C~~Mid~Instantiable, @unchecked Sendable~public~13,7
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, b: LazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,9,69
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~33,1,9
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~1,52
	C~generateMock: .public~Second~Instantiable, @unchecked Sendable~public~62
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~13,49,9,11
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: A, twin: LazilyInstantiated<Box<Int>>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let a: A^    @Received public let twin: LazilyInstantiated<Box<Int>>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<Box<Int>>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~48,18
	C~~Mid~Instantiable, @unchecked Sendable~public~1,0,89
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,33
	C~~B~Instantiable, @unchecked Sendable~public~23,30
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~0,19,69
	C~~B~Instantiable, @unchecked Sendable~public~35,69
	C~~Mid~Instantiable, @unchecked Sendable~public~20,7,24
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~46,69
	C~~B~Instantiable, @unchecked Sendable~public~35,3,52
	C~~Reader~Instantiable, @unchecked Sendable~public~130
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: LeafS?, second: Second) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.second = second^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: LeafS?, second: Second) -> A { A(anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder, leaf: leaf, second: second) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^    @Instantiated public let second: Second^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	C~generateDependencyTree: true~Mid~Instantiable~public~39
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~26,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LeafS, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    public static func mock(twin: LeafS, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) -> A { A(twin: twin, anyBBuilder: anyBBuilder, anyCBuilder: anyCBuilder) }^^    @Instantiated public let twin: LeafS^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: (any AbsentP)?, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Received public let twin: LeafS^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~44,41,32,33
	C~~B~Instantiable, @unchecked Sendable~public~1,73,42
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    public static func mock(bBuilder: SendableInstantiator<B>, reader: Reader) -> A { A(bBuilder: bBuilder, reader: reader) }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let reader: Reader^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~10,52
	C~~Mid~Instantiable, @unchecked Sendable~public~16,56,54
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,3
	C~~Root~Instantiable, @unchecked Sendable~public~35,11
	C~generateMock: true~A~Instantiable~public~26
	C~~B~Instantiable~public~27,16,24,42
	C~~Root~Instantiable~public~44,48
	C~~Mid~Instantiable~public~35
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, reader: Reader, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable, @unchecked Sendable~public~46,69
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,56,54
	C~generateMock: true~A~Instantiable~public~57,18,3
	C~~B~Instantiable~public~71,35
	C~~Root~Instantiable~public~71,48
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~21,57
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~63,1,24
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~35,7
	C~generateMock: .public~A~Instantiable~public~32,43
	C~generateMock: .public~B~Instantiable~public~33,16
	C~generateMock: .public~C~Instantiable~public~16
	C~generateMock: .public~Root~Instantiable~public~13
	C~generateMock: .public~B~Instantiable~public~27,35,3
	C~generateMock: .public~C~Instantiable~public~35
	C~generateMock: .public~Reader~Instantiable~public~30
	C~generateMock: .public~Mid~Instantiable~public~20,57
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    public static func mock(b: LazilyInstantiated<B>, readerBuilder: Instantiator<Reader>) -> A { A(b: b, readerBuilder: readerBuilder) }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,3
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~1
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~14
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,0
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~57
	C~~B~Instantiable, @unchecked Sendable~public~16,24,61
	C~~Root~Instantiable, @unchecked Sendable~public~59,1
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.renamed = renamed^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LeafS, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.bBuilder = bBuilder^    }^^    @Instantiated public let twin: LeafS^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, a: A, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.twin = twin^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let a: A^    @Received public let twin: LeafS^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, readerBuilder: Instantiator<Reader>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let engine: Engine^}
	C~~A~Instantiable~public~26,36
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LeafS, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    public static func mock(leaf: LeafS, b: B) -> A { A(leaf: leaf, b: b) }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let b: B^}
	C~~Mid~Instantiable, @unchecked Sendable~public~13,7,24
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~26,27,3
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~1,58,69
	C~generateMock: .public~Second~Instantiable, @unchecked Sendable~public~36
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: Instantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let leaf: Instantiator<Box<Int>>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~0,3
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.renamed = renamed^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~57,24
	C~~Root~Instantiable, @unchecked Sendable~public~1
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, c: C, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	C~generateMock: true~A~Instantiable~public~57,24
	C~~B~Instantiable~public~63,69
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~generateMock: .public~A~Instantiable~public~59,9,32,24
	C~~B~Instantiable~public~33,13,61
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.twin = twin^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<Box<Int>>, leaf: LazilyInstantiated<Box<Int>>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, leaf: SendableLazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, aBuilder: SendableInstantiator<A>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	C~~B~Instantiable, @unchecked Sendable~public~19,41,69
	C~~Mid~Instantiable, @unchecked Sendable~public~1,0,2,3
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~49,21,3,83
	C~~Root~Instantiable, @unchecked Sendable~public~35,7
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32,3
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,24,11
	C~~Root~Instantiable, @unchecked Sendable~public~6
	C~~A~Instantiable, @unchecked Sendable~public~8,57,129
	C~~B~Instantiable, @unchecked Sendable~public~8
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,17
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self) public let renamed: Instantiator<LeafS>^}
	C~generateMock: .public~A~Instantiable~public~32,3,83
	C~~Mid~Instantiable~public~13,49
	C~generateDependencyTree: true~Mid~Instantiable~public~50,51
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32,33,69
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~16,11,69
	C~~C~Instantiable~public~16,64
	C~~Second~Instantiable~public~79
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~9,48
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,62,11
	C~~A~Instantiable~public~26,3
	C~~B~Instantiable~public~27,18
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~8,26
	C~~B~Instantiable, @unchecked Sendable~public~8,27
	C~~Root~Instantiable, @unchecked Sendable~public~23,7,3
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.renamed = renamed^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~generateMock: .public~A~Instantiable~public~87,32,62,11
	C~generateMock: .public~B~Instantiable~public~33,20,88,69
	C~generateMock: .public~C~Instantiable~public~20
	C~generateMock: .public~Second~Instantiable~public~36
	C~generateMock: .public~Mid~Instantiable~public~35
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~78,0,19,24
	C~~B~Instantiable, @unchecked Sendable~public~78,13
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~41,6,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, readerBuilder: Instantiator<Reader>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Instantiated public let c: C^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, b: B, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.deep = deep^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let b: B^    @Instantiated public let deep: Deep^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(generateMock: .public)^public final class Deep: Instantiable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable~public~57,24,69
	C~~B~Instantiable~public~63,34,69
	C~generateMock: true~Root~Instantiable~public~37,48
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<any AP>, b: SendableLazilyInstantiated<any BP>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.second = second^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^    @Instantiated public let second: Second^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^}
	C~~A~Instantiable~public~32,2
	C~~B~Instantiable~public~71,16,2,24
	C~generateMock: true~Root~Instantiable~public~71,16,17
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: B^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let leaf: LeafS^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Instantiator<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<LeafS>?^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~37,49,83
	C~~B~Instantiable, @unchecked Sendable~public~53,60,3,34
	C~~Mid~Instantiable, @unchecked Sendable~public~21,16,26
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, leaf: LeafS, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS, anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: Instantiator<A>, twin: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: Instantiator<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, a: A, b: B, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: Box<Int>) {^        self.b = b^        self.leaf = leaf^    }^^    public static func mock(b: SendableLazilyInstantiated<B>, leaf: Box<Int>) -> A { A(b: b, leaf: leaf) }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Received public let leaf: Box<Int>^}
	C~~B~Instantiable, @unchecked Sendable~public~74,69
	C~~Second~Instantiable, @unchecked Sendable~public~30
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~6,46,11
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~41,48
	C~~Mid~Instantiable, @unchecked Sendable~public~13,7,73
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, c: SendableLazilyInstantiated<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~47
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~59,26,24,69
	C~~B~Instantiable, @unchecked Sendable~public~27,23,61,69
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,3,36
	C~~Root~Instantiable, @unchecked Sendable~public~20,57
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Instantiator<LeafS>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~32,73
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~33,69
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~35,32
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~49,60
	C~~B~Instantiable, @unchecked Sendable~public~1,73
	C~~Root~Instantiable, @unchecked Sendable~public~13,7,3
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~26,3,83
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~35
	C~~Reader~Instantiable~public~28
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<Box<Int>>, leaf: LazilyInstantiated<Box<Int>>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    public static func mock(twin: LazilyInstantiated<Box<Int>>, leaf: LazilyInstantiated<Box<Int>>, bBuilder: Instantiator<B>) -> A { A(twin: twin, leaf: leaf, bBuilder: bBuilder) }^^    @Instantiated public let twin: LazilyInstantiated<Box<Int>>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: ErasedInstantiator<(), AnyA>, twin: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let twin: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~A~Instantiable~public~26,9
	C~~B~Instantiable~public~27,16,24
	C~~C~Instantiable~public~16,18
	C~generateMock: true~Root~Instantiable~public~13,7
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.deep = deep^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received public let leaf: LazilyInstantiated<LeafS>^}
	C~~B~Instantiable, @unchecked Sendable~public~71,16,41,3
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~71,13,49,2
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, renamed: Box<Int>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.second = second^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^    @Instantiated public let second: Second^}
	C~~B~Instantiable, @unchecked Sendable~public~71,1
	C~~Reader~Instantiable, @unchecked Sendable~public~80
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~71,18,48
	C~~Mid~Instantiable, @unchecked Sendable~public~18,20,3
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, a: LazilyInstantiated<A>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: Instantiator<Box<Int>>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let reader: Reader^}
	C~~A~Instantiable~public~37,32
	C~~B~Instantiable~public~33,3,34
	C~~Mid~Instantiable~public~35,32
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>) {^        self.b = b^        self.c = c^    }^^    public static func mock(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>) -> A { A(b: b, c: c) }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~21,48
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,64
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^    @Received public let twin: Box<Int>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~~B~Instantiable, @unchecked Sendable~public~63,58,69
	C~~Second~Instantiable, @unchecked Sendable~public~79
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, twin: Instantiator<Box<Int>>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Received public let twin: Instantiator<Box<Int>>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated public let mid: Mid^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~6
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~41,26,27
	C~~B~Instantiable, @unchecked Sendable~public~78,20
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~13,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Instantiator<LeafS>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.bBuilder = bBuilder^    }^^    @Instantiated public let twin: Instantiator<LeafS>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~21,33,20
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~53,20
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~15
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~35,24
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, leaf: (any AbsentP)?, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, leaf: Instantiator<Box<Int>>, a: SendableLazilyInstantiated<A>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, reader: Reader, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let reader: Reader^    @Received public let leaf: LeafS^}
	C~generateMock: .public~B~Instantiable~public~16,45
	C~generateMock: .public~Mid~Instantiable~public~13,7
	C~~C~Instantiable, @unchecked Sendable~public~1,14
	C~~A~Instantiable, @unchecked Sendable~public~46,73
	C~~B~Instantiable, @unchecked Sendable~public~2,74
	C~~B~Instantiable, @unchecked Sendable~public~16,62,69
	C~~A~Instantiable, @unchecked Sendable~public~2,10
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, leaf: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Box<Int>?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~1,0,3
	C~generateMock: .public~A~Instantiable~public~32,73,69
	C~generateMock: .public~B~Instantiable~public~33,20
	C~generateMock: .public~Root~Instantiable~public~13,49
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, aBuilder: SendableInstantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: LazilyInstantiated<Box<Int>>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let second: Second^}
	C~generateMock: .public~A~Instantiable~public~49,14,69
	C~~B~Instantiable~public~60,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.c = c^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	C~generateMock: .public~A~Instantiable~public~26,3,59
	C~~B~Instantiable~public~35,61
	C~generateMock: true~Root~Instantiable~public~5,9
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~21,26
	C~~B~Instantiable, @unchecked Sendable~public~27,34
	C~~Root~Instantiable, @unchecked Sendable~public~37,1,0,24
	C~~Reader~Instantiable, @unchecked Sendable~public~129
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,8,3
	C~generateMock: .public~B~Instantiable~public~27,35,58
	C~generateMock: .public~Reader~Instantiable~public~14
	C~generateMock: .public~Second~Instantiable~public~72
	C~generateMock: .public~Mid~Instantiable~public~13,7,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Box<Int>>, b: B) {^        self.leaf = leaf^        self.b = b^    }^^    public static func mock(leaf: LazilyInstantiated<Box<Int>>, b: B) -> A { A(leaf: leaf, b: b) }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let b: B^}
	C~~B~Instantiable, @unchecked Sendable~public~35,4,69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,17
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, engine: Engine) {^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    public static func mock(anyBBuilder: SendableErasedInstantiator<(), AnyB>, engine: Engine) -> A { A(anyBBuilder: anyBBuilder, engine: engine) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let engine: Engine^}
	C~~B~Instantiable, @unchecked Sendable~public~12,16,69
	C~~C~Instantiable, @unchecked Sendable~public~16,28
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(twin: Instantiator<Box<Int>>, b: LazilyInstantiated<B>) {^        self.twin = twin^        self.b = b^    }^^    public static func mock(twin: Instantiator<Box<Int>>, b: LazilyInstantiated<B>) -> A { A(twin: twin, b: b) }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated public let b: LazilyInstantiated<B>^}
	C~~B~Instantiable, @unchecked Sendable~public~63,1,30,86
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, b: LazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, leaf: Instantiator<LeafS>, readerBuilder: Instantiator<Reader>, second: Second, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<LeafS>.self) public let renamed: Instantiator<LeafS>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, other: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~46,24,69
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~74,69
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~28
	C~~A~Instantiable, @unchecked Sendable~public~26,3
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~23,7,11
	C~generateMock: .public~A~Instantiable~public~26,8,83
	C~~B~Instantiable~public~27,16,58,86
	C~~Root~Instantiable~public~5,85
	C~~Mid~Instantiable~public~16,3
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, a: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, anyABuilder: ErasedInstantiator<(), AnyA>, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let twin: LeafS^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: LeafS, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: LeafS^    @Instantiated public let mid: Mid^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LazilyInstantiated<LeafS>, b: B, c: C, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.c = c^    }^^    @Instantiated public let twin: LazilyInstantiated<LeafS>^    @Instantiated public let b: B^    @Instantiated public let c: C^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, twin: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received public let twin: LazilyInstantiated<LeafS>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, b: B, renamed: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Instantiated public let a: A^    @Instantiated public let b: B^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self) public let renamed: LeafS^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    public static func mock(bBuilder: Instantiator<B>, reader: Reader) -> A { A(bBuilder: bBuilder, reader: reader) }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, cBuilder: Instantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.cBuilder = cBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, leaf: Box<Int>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<any AP>, b: LazilyInstantiated<any BP>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: LeafS, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: LeafS^    @Instantiated public let engine: Engine^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Instantiator<LeafS>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,8,77
	C~~B~Instantiable, @unchecked Sendable~public~12,75
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,2,24
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~77,26
	C~~B~Instantiable~public~35,75
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: Box<Int>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^    }^^    public static func mock(twin: Box<Int>, anyBBuilder: ErasedInstantiator<(), AnyB>) -> A { A(twin: twin, anyBBuilder: anyBBuilder) }^^    @Instantiated public let twin: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<Box<Int>>, anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.twin = twin^    }^^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, renamed: Instantiator<Box<Int>>?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.renamed = renamed^        self.engine = engine^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true) public let renamed: Instantiator<Box<Int>>?^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: B, c: C, engine: Engine) {^        self.b = b^        self.c = c^        self.engine = engine^    }^^    public static func mock(b: B, c: C, engine: Engine) -> A { A(b: b, c: c, engine: engine) }^^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Instantiated public let engine: Engine^}
	C~~B~Instantiable, @unchecked Sendable~public~23,34
	C~~B~Instantiable, @unchecked Sendable~public~23,41
	C~~Mid~Instantiable, @unchecked Sendable~public~20,57,41,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~57,11
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~31
	C~generateMock: .public~Second~Instantiable, @unchecked Sendable~public~14
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~16,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, c: C, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(readerBuilder: Instantiator<Reader>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~~A~Instantiable~public~32,52
	C~~B~Instantiable~public~16,9,61
	C~generateMock: true~Root~Instantiable~public~5,59
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~35,3
	C~~B~Instantiable, @unchecked Sendable~public~19,1,30,69
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~10,12,28
	C~~B~Instantiable, @unchecked Sendable~public~23,3
	C~~Root~Instantiable, @unchecked Sendable~public~6,7
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<any AP>, b: SendableLazilyInstantiated<any BP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.b = b^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, c: SendableLazilyInstantiated<C>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf0: LeafS, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf0 = leaf0^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf0: LeafS^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self) public let leaf: LeafS^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, leaf: SendableLazilyInstantiated<LeafS>?, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: LeafS^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LeafS, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.midBuilder = midBuilder^    }^^    @Instantiated public let twin: LeafS^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	C~~B~Instantiable, @unchecked Sendable~public~13,58
	C~~Second~Instantiable, @unchecked Sendable~public~28
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~23
	C~~B~Instantiable~public~20,36
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~0,19
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~2,5
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~35,32,28
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: B^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, aBuilder: Instantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, aBuilder: SendableInstantiator<A>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, c: C, aBuilder: Instantiator<A>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.c = c^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let token: Token^    @Instantiated public let c: C^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.mid = mid^    }^^    @Instantiated public let token: Token^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, a: A, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~8,12,3
	C~~C~Instantiable, @unchecked Sendable~public~78,35
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~1,0
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Box<Int>, b: B, renamed: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.renamed = renamed^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let b: B^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self) public let renamed: Box<Int>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: ErasedInstantiator<(), AnyA>, twin: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let twin: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<LeafS>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, a: A, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let a: A^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~46,14
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,2,28
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~12,13,69
	C~generateMock: .public~Second~Instantiable, @unchecked Sendable~public~30
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~1,17,11
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.deep = deep^    }^^    @Instantiated public let b: B^    @Instantiated public let deep: Deep^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, aBuilder: SendableInstantiator<A>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let c: C^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, leaf0: LazilyInstantiated<LeafS>, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.leaf0 = leaf0^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafS.self) public let leaf: LeafS^    @Instantiated public let leaf0: LazilyInstantiated<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~87,32,83
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~33,1,24,88
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~36
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~16,17,11
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~2,10,12,69
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~2,1
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~23,10,24
	C~~C~Instantiable, @unchecked Sendable~public~16,52
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~13,7
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    public static func mock(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) -> A { A(bBuilder: bBuilder, cBuilder: cBuilder) }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~18,48
	C~~Mid~Instantiable, @unchecked Sendable~public~18,6,46,24
	C~generateMock: .public~A~Instantiable~public~49,24
	C~~B~Instantiable~public~58
	C~~Reader~Instantiable~public~82
	C~~Second~Instantiable~public~43
	C~~Mid~Instantiable~public~8,13
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, bBuilder: SendableInstantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, cBuilder: SendableInstantiator<C>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.cBuilder = cBuilder^        self.a = a^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>, a: SendableLazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~0,9
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, a: A, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let a: A^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<LeafS>?^}
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~19,1,24
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~43
	C~generateMock: .public~A~Instantiable~public~18,32,33,69
	C~~B~Instantiable~public~18,20
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~21,50,51
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~37,53,57,24
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~63,23,34
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true) public let renamed: Instantiator<Box<Int>>?^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~85,78,57
	C~~B~Instantiable, @unchecked Sendable~public~78,63,3,86
	C~~Mid~Instantiable, @unchecked Sendable~public~8,6,46
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, aBuilder: Instantiator<A>, other: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^    }^^    @Instantiated public let leaf: LeafS^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^}
	C~~B~Instantiable~public~71,16,41,75
	C~generateMock: .public~Root~Instantiable~public~71,35,7,2,24,77
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: LazilyInstantiated<A>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(reader: Reader, twin: LeafS, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let reader: Reader^    @Received public let twin: LeafS^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<LeafS>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<LeafS>?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: LeafS, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.mid = mid^    }^^    @Instantiated public let twin: LeafS^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class A: Instantiable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>) -> A { A(anyBBuilder: anyBBuilder) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~~B~Instantiable~public~21,33
	C~~C~Instantiable~public~18,35
	C~generateMock: true~Root~Instantiable~public~20,57,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LeafS, anyBBuilder: SendableErasedInstantiator<(), AnyB>, deep: Deep) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    public static func mock(leaf: LeafS, anyBBuilder: SendableErasedInstantiator<(), AnyB>, deep: Deep) -> A { A(leaf: leaf, anyBBuilder: anyBBuilder, deep: deep) }^^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	C~~C~Instantiable, @unchecked Sendable~public~21,1
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,24
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, c: C, aBuilder: SendableInstantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.c = c^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated public let c: C^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let token: Token^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: SendableLazilyInstantiated<A>, otherBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<Box<Int>>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<LeafS>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: SendableLazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, b: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^    }^^    public static func mock(twin: Instantiator<Box<Int>>, b: LazilyInstantiated<B>) -> A { A(twin: twin, b: b) }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^    }^^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true) public let renamed: Instantiator<Box<Int>>?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, secondBuilder: Instantiator<Second>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.secondBuilder = secondBuilder^    }^^    @Received public let leaf: Box<Int>^    @Instantiated public let secondBuilder: Instantiator<Second>^}
	C~generateMock: .public~A~Instantiable~public~85,26
	C~~B~Instantiable~public~73,86
	C~~B~Instantiable, @unchecked Sendable~public~53,63,3
	C~~Mid~Instantiable, @unchecked Sendable~public~54,56,13
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<LeafS>, b: SendableLazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<LeafS>^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received public let leaf: LeafS^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: Instantiator<A>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: Instantiator<A>^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    public static func mock(b: B, leaf: Box<Int>) -> A { A(b: b, leaf: leaf) }^^    @Instantiated public let b: B^    @Instantiated public let leaf: Box<Int>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>, leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let leaf: Instantiator<LeafS>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.mid = mid^    }^^    @Instantiated public let token: Token^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, other: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let other: A^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: LeafS, leaf: LeafS, anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let twin: LeafS^    @Instantiated public let leaf: LeafS^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, twin: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Received public let twin: LeafS^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LeafS^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let second: Second^}
	C~~B~Instantiable, @unchecked Sendable~public~24,64
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: Instantiator<A>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    public static func mock(leaf: Box<Int>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) -> A { A(leaf: leaf, anyBBuilder: anyBBuilder) }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, anyCBuilder: SendableErasedInstantiator<(), AnyC>, a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyCBuilder = anyCBuilder^        self.a = a^    }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, renamed: Box<Int>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Box<Int>.self, onlyIfAvailable: true) public let renamed: Box<Int>?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~59,57
	C~~B~Instantiable, @unchecked Sendable~public~9,63,1,3,61
	C~~C~Instantiable, @unchecked Sendable~public~18,1
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	C~~A~Instantiable, @unchecked Sendable~public~46,74,83
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~9,5
	C~~Mid~Instantiable, @unchecked Sendable~public~20,36,11
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Box<Int>>?^}
	C~generateMock: .public~A~Instantiable~public~32,83
	C~~Mid~Instantiable~public~16,8,3
	C~~B~Instantiable, @unchecked Sendable~public~12,41
	C~~A~Instantiable, @unchecked Sendable~public~10,12,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(twin: Box<Int>, b: SendableLazilyInstantiated<B>) {^        self.twin = twin^        self.b = b^    }^^    public static func mock(twin: Box<Int>, b: SendableLazilyInstantiated<B>) -> A { A(twin: twin, b: b) }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	C~~B~Instantiable, @unchecked Sendable~public~1,75
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~6,46,3
	C~~B~Instantiable, @unchecked Sendable~public~35,18,69
	C~~C~Instantiable, @unchecked Sendable~public~35,18
	C~~A~Instantiable~public~26,24,83
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~39,79
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~46,74
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~5,21
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~1
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(leaf: Box<Int>, b: LazilyInstantiated<B>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^        self.engine = engine^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Box<Int>>, twin: Box<Int>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let leaf: LazilyInstantiated<Box<Int>>^    @Received public let twin: Box<Int>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: Box<Int>, leaf0: Box<Int>, a: A, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf0 = leaf0^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let twin: Box<Int>^    @Instantiated public let leaf0: Box<Int>^    @Instantiated public let a: A^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Instantiator<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Instantiator<LeafS>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Instantiator<LeafS>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: Instantiator<LeafS>^    @Instantiated public let reader: Reader^}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~39,40
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~10,12
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~41,16,3
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~10,36
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~5,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,0,53
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~46,3
	C~~Mid~Instantiable, @unchecked Sendable~public~13,49
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, b: B, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let twin: Instantiator<Box<Int>>^    @Instantiated public let b: B^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(twin: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^    }^^    @Received public let twin: Instantiator<Box<Int>>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true) public let renamed: Instantiator<Box<Int>>?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~0,43
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~19,35,58
	C~~A~Instantiable~public~32,33,41,44
	C~~B~Instantiable~public~35,42
	C~~C~Instantiable~public~35,41
	C~generateMock: true~Root~Instantiable~public~13,49,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: LazilyInstantiated<LeafS>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: LazilyInstantiated<LeafS>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: LazilyInstantiated<C>, leaf: LeafS, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let leaf: LeafS^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Box<Int>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Box<Int>.self) public let leaf: Box<Int>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf0: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf0 = leaf0^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let leaf0: Box<Int>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>) {^        self.b = b^        self.c = c^    }^^    public static func mock(b: LazilyInstantiated<B>, c: LazilyInstantiated<C>) -> A { A(b: b, c: c) }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let c: LazilyInstantiated<C>^}
	C~~C~Instantiable, @unchecked Sendable~public~9,23
	C~~Mid~Instantiable, @unchecked Sendable~public~6,46,3
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: B^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafS?^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~generateMock: .public~A~Instantiable~public~32
	C~generateMock: .public~B~Instantiable~public~62,61
	C~generateMock: .public~Root~Instantiable~public~59,9,5
	C~generateMock: .public~Mid~Instantiable~public~20,7,62
	C~~A~Instantiable, @unchecked Sendable~public~32,33,41,69
	C~~C~Instantiable, @unchecked Sendable~public~23,41
	C~~A~Instantiable, @unchecked Sendable~public~23,83
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~21,48
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,79
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~23,24
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~20,7
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: LeafS?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafS.self, onlyIfAvailable: true) public let renamed: LeafS?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: Box<Int>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received public let leaf: Box<Int>^}
	S~@Instantiable(generateMock: true)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: Instantiator<Box<Int>>, readerBuilder: Instantiator<Reader>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: Instantiator<Box<Int>>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, aBuilder: SendableInstantiator<A>, leaf: Instantiator<Box<Int>>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: Instantiator<Box<Int>>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: Instantiator<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Box<Int>>.self, onlyIfAvailable: true) public let renamed: Instantiator<Box<Int>>?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~generateMock: true~A~Instantiable, @unchecked Sendable~public~46
	C~~B~Instantiable, @unchecked Sendable~public~35,24,11
	C~~Root~Instantiable, @unchecked Sendable~public~48,9
	C~~Mid~Instantiable, @unchecked Sendable~public~1,17,9
	C~~B~Instantiable, @unchecked Sendable~public~60,24,34
	C~~Mid~Instantiable, @unchecked Sendable~public~21,1,0
	C~~A~Instantiable~public~41,57,63
	C~~B~Instantiable~public~35,3,69
	C~generateMock: true~Root~Instantiable~public~35,32
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~57,63,24,69
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~generateDependencyTree: true~Mid~Instantiable~public~50,51,24
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~32,69
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable~public~35,86
	C~generateMock: true~Root~Instantiable~public~85,48
	C~~Second~Instantiable, @unchecked Sendable~public~80
	C~~Mid~Instantiable, @unchecked Sendable~public~16,26,24,11
	C~~A~Instantiable, @unchecked Sendable~public~32,9
	C~~B~Instantiable, @unchecked Sendable~public~33,69
	C~~C~Instantiable, @unchecked Sendable~public~13,9
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~23,7,24,11
	C~~A~Instantiable, @unchecked Sendable~public~78,26,24
	C~~B~Instantiable, @unchecked Sendable~public~27,13
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~8,6
	C~~A~Instantiable, @unchecked Sendable~public~49,60,69
	C~~B~Instantiable, @unchecked Sendable~public~1,28
	C~~Mid~Instantiable, @unchecked Sendable~public~20,7
	C~generateMock: .public~Root~Instantiable~public~35,24
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~20
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Box<Int>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    public static func mock(leaf: Box<Int>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) -> A { A(leaf: leaf, anyBBuilder: anyBBuilder) }^^    @Instantiated public let leaf: Box<Int>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	C~~B~Instantiable, @unchecked Sendable~public~71,2,12,20,3
	C~~Mid~Instantiable, @unchecked Sendable~public~8,23,10
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    public static func mock(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader) -> A { A(anyBBuilder: anyBBuilder, reader: reader) }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: LazilyInstantiated<Box<Int>>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Box<Int>>?^}
	C~~Reader~Instantiable, @unchecked Sendable~public~93,95
	C~~Provider~Instantiable, @unchecked Sendable~public~24,98,95
	C~~Provider~Instantiable, @unchecked Sendable~public~24,94
	C~~Opener~Instantiable, @unchecked Sendable~public~91,98,95
	C~~Provider~Instantiable, @unchecked Sendable~public~24,94,95
	C~~Provider~Instantiable, @unchecked Sendable~public~24,97,95
	C~~Opener~Instantiable, @unchecked Sendable~public~91,100
	C~~Provider~Instantiable, @unchecked Sendable~public~24,100
	C~~Reader~Instantiable, @unchecked Sendable~public~93,98,95
	C~~Reader~Instantiable, @unchecked Sendable~public~93,97
	C~~Reader~Instantiable, @unchecked Sendable~public~93,100,95
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,97
	C~~Hub~Instantiable, @unchecked Sendable~public~24,92,100,95
	C~~Opener~Instantiable, @unchecked Sendable~public~114,100
	C~~Opener~Instantiable, @unchecked Sendable~public~114,98
	C~~Opener~Instantiable, @unchecked Sendable~public~115,98
	C~~Opener~Instantiable, @unchecked Sendable~public~116,100
	C~~Opener~Instantiable, @unchecked Sendable~public~116,98
	C~~Opener~Instantiable, @unchecked Sendable~public~117,98
	C~~Provider~Instantiable, @unchecked Sendable~public~93,94
	C~~Provider~Instantiable, @unchecked Sendable~public~93,100
	C~~Provider~Instantiable, @unchecked Sendable~public~114,94
	C~~Provider~Instantiable, @unchecked Sendable~public~114,100
	"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first 250 hold every value, and then the most pairs of values these many apps hold, each of the matrix's kits gives its apps; the rest follow in the set's order. A
	/// new app goes at the end, so that the seeds of the others stay.
	static let list = """
	0 1 2 3 4 5 6 7 8 9
	0 1 2 3 10 11 12 13 7 14 15 16 17 18
	0 1 2 3 19 20 6 7 21
	0 1 2 3 19 22 23 24 25 26 7 8 27
	28 29 1 3 22 30 31 32
	0 33 34 35 36 37 7 38 39
	0 29 1 3 40 41 42 43 7 44
	0 45 29 1 22 46 47 48 49 50 51 7 52
	0 33 34 3 22 23 53 7 54 55
	0 29 1 19 22 35 56 57 58 7 59
	0 60 61 62 3 22 46 63 64 65 66 67 7 68
	0 33 34 19 22 69 70 71 72 7 73 74
	28 33 34 19 75 76 77 78 79
	0 45 33 34 3 22 46 80 81 82 83 7 84
	0 33 34 3 19 85 86 7 87 88
	0 33 34 3 19 89 90 91 92 7 8 93
	0 94 1 95 14 96 97 98 99 100 101 7 102 103
	0 33 34 19 104 105 106 7 107
	0 29 1 3 108 109 110 7 111 112 113 8
	0 33 34 10 11 114 7 14 96 115 116 117 118 119
	0 29 1 120 121 122 7 123 124
	28 33 34 3 95 14 96 125 126 127 128 18 129
	28 45 33 34 3 19 130 131 132 133 134 135
	28 29 1 3 19 136 137 132 138 139 140
	0 33 34 108 141 7 19 142 143 144
	28 33 34 145 70 146 147 148
	0 29 1 108 109 149 150 7 22 46 151 152 153 38
	0 29 1 154 155 156 157 7 158 159
	0 45 29 1 19 22 35 160 161 162 7 38 163
	0 94 1 95 164 165 100 101 7 166
	0 167 1 62 3 19 168 169 91 170 171 7 172
	0 94 1 95 173 174 175 176 177 7 178 179
	0 94 1 10 180 7 95 181 182 183 184 185
	0 94 1 3 10 186 187 7 188 189 190 191 18
	0 33 34 3 10 11 192 7 193 194 190 128 195
	28 1 2 196 19 197 198 199 200 201
	28 1 2 196 3 22 46 202 203 132 204 205 206
	28 1 2 3 19 207 6 8 208
	28 1 2 19 209 210 211 212 38 213
	0 1 2 3 19 214 215 216 7 8 217
	0 1 2 19 218 219 220 221 7 222 223
	0 1 2 95 224 225 7 226
	28 1 2 196 3 19 227 228 229 230 231 232
	28 1 2 3 19 233 234 235 236 237 205 238
	28 1 2 19 22 46 239 48 156 240 241 242
	28 1 2 243 3 244 245 246 247 248 249
	28 1 2 196 19 22 46 250 251 252 253 254
	0 1 2 19 255 256 257 258 7 222 259
	28 1 2 22 46 260 261 199 262 263 222 264
	28 1 2 196 22 19 46 265 266 267 268 253 269
	28 1 2 196 22 46 270 48 156 271 272 273
	0 60 61 274 22 275 276 277 7 278 279
	28 33 34 243 14 96 280 281 175 282 283 284
	28 29 1 3 22 46 285 286 287 288 289 290
	28 94 1 243 3 291 292 293 294
	28 94 1 3 95 14 96 295 296 297 298 299 300
	28 45 33 34 301 302 156 50 303 222 304
	28 33 34 22 46 19 305 306 220 307 308 222 309
	28 33 34 19 22 310 311 147 312
	0 29 1 313 314 315 58 7 38 316
	28 33 34 22 46 19 310 317 318 72 319 320
	28 29 1 3 321 322 323 170 324 8 325
	28 60 61 326 95 327 328 329 330 331
	0 45 33 34 3 19 22 332 333 334 83 7 335
	28 33 34 19 22 46 336 337 156 338 339 340
	28 29 1 341 342 343 344 345
	28 94 1 95 346 347 99 348 349 350
	28 351 1 62 196 3 352 353 132 324 354 355
	28 60 61 62 3 19 356 357 358 359 360
	28 33 34 361 362 308 363 279
	28 33 34 196 3 19 364 365 366 205 367
	0 29 1 3 22 46 19 368 369 91 7 370
	28 33 34 196 3 22 46 371 372 373 374 375 205 376
	0 377 1 326 378 379 175 176 7 380 381
	28 33 34 3 382 383 384 385 386
	28 33 34 3 95 387 126 388 389 390 391 392
	0 167 1 62 3 393 394 395 7 396 397
	0 29 1 22 46 19 398 48 257 58 7 222 399
	28 29 1 196 400 401 199 58 253 402
	28 33 34 403 404 199 405 406 407
	28 29 1 408 409 410 150 253 411
	0 33 34 19 22 46 412 413 71 414 7 222 415
	28 167 1 274 22 46 19 310 416 417 161 418 419
	0 1 2 196 22 46 19 420 421 422 241 7 423 424
	0 1 2 3 19 22 425 86 25 7 426
	28 1 2 35 210 427 423 428
	28 1 2 243 95 429 430 99 431 432 433
	28 1 2 196 19 434 435 436 437 438 439
	28 1 2 243 440 441 329 442 443 444 445 433
	28 1 2 196 3 446 447 65 448 375 449 450
	28 1 2 3 19 451 452 91 449 453
	28 1 2 196 3 19 454 455 132 456 375 449 457
	28 1 2 3 95 458 459 13 460 461
	28 1 2 196 19 462 463 464 465 466 438 467
	28 1 2 196 3 22 46 468 469 65 25 375 470
	28 1 2 196 3 471 472 473 474 475 476
	28 1 2 3 477 236 478
	28 1 2 196 22 19 46 479 143 220 480 481
	28 1 2 196 3 482 483 484 485 486 487
	28 1 2 22 46 488 489 199 480 200 490 491
	28 1 2 19 22 492 493 220 494 438 495
	28 1 2 3 19 22 46 496 497 91 26 486 498
	28 1 2 196 19 499 500 501 502 466 438 503
	28 1 2 3 14 96 504 505 506 507 508 509
	28 1 2 3 19 510 511 91 6 512 513 514
	28 1 2 14 96 515 516 117 517 518
	28 1 2 3 19 519 520 521 522 523 524 525
	28 1 2 196 3 19 22 526 527 512 513 528
	28 1 2 196 19 529 530 531 279
	0 1 2 196 3 22 532 383 375 7 486 93
	28 1 2 3 19 22 46 533 534 132 236 524 367
	0 1 2 243 10 11 535 536 537 7 538 539 175 432
	0 1 2 3 10 540 7 95 541 126 542 543
	28 29 1 544 210 199 157 545 546
	28 29 1 196 547 548 410 549
	28 550 1 326 551 552 329 348 553 554 555
	28 377 1 556 3 95 557 558 559 560
	28 60 61 326 14 96 561 562 175 118 554 563
	28 94 1 3 95 564 565 388 566 567 568
	28 60 61 326 243 95 14 569 570 175 571 444 572 573
	28 45 29 1 196 19 22 46 574 70 71 575 162 576
	28 33 34 3 577 578 579 580 581
	28 60 61 326 14 96 582 583 584 585 554 586
	0 33 34 196 3 108 587 7 22 588 589 66 449
	28 94 1 243 3 95 590 591 388 592 593
	28 29 1 196 19 594 595 257 575 596 597
	28 33 34 3 22 598 599 600 601
	28 33 34 243 3 14 602 603 604 605 606
	28 29 1 196 19 607 608 609 610 611
	28 33 34 196 19 22 46 612 613 71 405 438 597
	28 33 34 196 614 615 616 490 617
	0 33 34 618 619 117 620 7 432 621
	28 29 1 19 22 622 623 199 624 625
	0 94 1 243 14 96 626 627 628 184 7 517 629
	0 60 61 62 196 3 108 630 7 19 631 632 91 633
	0 29 1 196 19 22 634 635 636 157 7 423 637
	28 33 34 243 3 95 638 639 190 128 640 641
	28 33 34 3 19 642 643 486 644
	28 33 34 19 22 46 645 646 647 648 438 649
	28 33 34 196 3 19 650 651 66 652 653
	28 29 1 654 655 656 657 531 658
	0 33 34 243 3 659 660 190 580 7 661 662
	28 663 94 1 243 3 95 664 665 666 667 668 669
	28 29 1 3 19 670 671 672 673 674 675
	0 60 61 62 3 22 46 676 677 287 384 678 7 679
	0 33 34 19 22 607 680 199 307 681 7 531 495
	28 45 29 1 196 3 19 682 683 91 684 449 685
	28 29 1 196 3 686 687 132 688 475 689
	0 94 1 243 3 95 690 691 692 191 7 543 129
	0 663 94 1 243 3 95 693 694 695 696 7 697 698
	28 33 34 3 19 699 700 521 678 701
	28 45 33 34 196 3 22 46 702 703 287 83 704 375 486 705
	28 29 1 196 706 707 708 150 709 710 711
	28 663 33 34 95 712 713 714 715 716
	28 33 34 196 3 19 717 718 521 358 719
	28 29 1 196 3 19 720 721 722 475 723
	28 33 34 196 3 19 724 725 65 726 727 674 728
	28 29 1 3 19 729 730 731 732
	28 94 1 95 733 734 175 735 553 736
	28 94 1 95 737 738 553 739 740
	0 29 1 22 46 19 741 742 257 58 7 743
	0 33 34 196 3 108 109 110 7 744 745 287 358 449
	28 351 1 274 19 746 747 748 122 749
	28 29 1 196 19 22 46 750 751 199 150 752 530 753
	28 29 1 196 754 755 756 757
	28 33 34 3 19 22 46 758 759 760 761 762
	28 33 34 95 14 763 165 282 764 765
	28 33 34 3 766 767 768 769 770
	28 29 1 3 771 772 773 674 774
	28 29 1 196 3 19 22 46 775 776 521 288 375 777
	28 29 1 196 19 778 779 780 575 710 781
	28 60 61 62 3 19 782 783 521 358 727 784
	0 45 29 1 3 108 785 7 786 787 788 789 449
	28 94 1 3 95 790 126 791 792 793
	28 33 34 196 19 794 795 405 710 796
	28 33 34 243 3 797 798 799 800 801 802
	28 33 34 19 803 804 805 806 807 808
	28 29 1 196 19 809 810 811 812 466 813
	28 351 1 274 22 46 814 815 816 817 818 819
	0 94 1 10 11 820 7 14 95 96 821 822 99 184 101 823
	28 29 1 19 824 825 826 545 490 279
	28 33 34 827 828 708 338 829
	0 33 34 95 14 712 830 831 585 7 832
	28 33 34 3 19 22 833 834 835 836 837 513 838
	28 33 34 3 95 14 96 839 840 388 841 697 842
	28 33 34 3 843 844 845 133 846
	28 167 1 274 19 847 848 257 575 849 850
	28 663 94 1 243 14 851 852 853 854 855
	28 33 34 243 3 14 856 857 640 858 859
	28 33 34 196 3 19 22 46 860 861 862 863 864
	28 45 33 34 19 865 866 867 162 868 869
	28 29 1 196 870 871 575 710 872
	28 45 33 34 19 22 873 874 156 875 490 876
	0 33 34 3 877 878 879 7 880
	0 29 1 196 108 109 881 7 19 882 883 752 423
	28 33 34 3 19 22 884 885 287 92 727 449 886
	28 45 29 1 3 887 888 395 288 889 890
	28 33 34 243 891 892 175 893 894
	28 33 34 22 46 895 896 199 338 423 897
	28 29 1 3 898 899 900 486 901
	28 45 29 1 3 19 902 903 82 904 905
	0 377 1 326 10 906 100 7 907 908 909 910
	28 663 33 34 243 3 95 911 912 913 697 914
	0 29 1 3 19 915 171 7 916 917
	28 29 1 918 919 920 921
	28 29 1 196 19 22 922 923 220 609 924 925
	28 29 1 196 3 19 926 927 287 170 375 928 929
	28 663 33 34 243 3 930 931 932 933 508 934
	0 29 1 196 3 108 935 7 936 937 132 938
	28 33 34 243 14 939 940 620 432 433
	0 663 94 1 243 10 941 942 7 943 944 444 945
	28 167 1 274 196 19 22 946 947 220 157 948
	28 29 1 949 950 951 609 531 952
	28 29 1 196 22 953 954 955 956 957
	28 33 34 196 19 22 958 959 307 960 961
	28 33 34 3 14 96 962 963 297 964 460 965
	28 60 61 274 19 22 607 966 156 338 967 968
	28 969 970 971 972 973 974 975
	28 969 970 976 977 978 974 979
	28 969 970 980 981 973 974 982
	28 969 970 983 984 985 974 982
	28 969 986 971 987 978 974 982
	28 969 988 989 990 991 974 979
	28 969 992 993 981 994 974 982
	28 969 970 995 996 997 974 998
	28 969 970 980 996 999 974 975
	28 969 970 976 996 985 974 1000
	28 969 1001 971 996 973 974 975
	28 969 1002 971 996 978 974 998
	28 969 986 989 996 1003 974 1000
	28 969 1004 1005 996 978 974 982
	28 969 992 976 1006 991 974 982
	28 969 1007 989 977 999 974 998
	28 969 1008 989 977 999 974 998
	28 969 1009 989 977 999 974 998
	28 969 1010 989 977 999 974 998
	28 969 1011 989 977 1012 1013 974 998
	28 969 1014 1015 977 999 974 998
	28 969 1011 989 1016 999 974 998
	28 969 1011 989 1017 999 974 998
	28 969 1011 989 1018 999 974 998
	28 969 1011 989 1019 999 974 998
	28 969 1011 989 977 999 974 1020
	28 969 1011 989 977 999 974 1021
	28 969 1022 989 977 999 974 998
	28 969 1023 989 977 999 974 998
	28 969 1024 989 977 999 974 998
	28 1025 1011 989 977 999 974 998
	28 1026 1011 989 977 999 974 998
	28 1027 1011 989 977 999 974 998
	28 1 2 3 22 46 1028 1029 65 1030 8 1031
	28 1 2 3 19 1032 1033 132 6 1034 1035
	28 1 2 3 95 14 1036 1037 1038
	0 1 2 3 1039 1040 7 8 232
	28 1 2 19 22 1041 1042 199 262 38 1043
	0 1 2 108 109 1044 480 7 22 46 19 1045 1046 220 222
	28 1 2 3 1047 1048 246 1049 18 1050
	28 1 2 1051 258 222 1052
	0 1 2 3 22 46 1053 1054 395 6 7 1055
	0 1 2 3 19 22 46 1056 1054 395 25 7 1057
	28 1 2 3 95 1058 1059 190 542 195 1060
	28 1 2 3 95 1061 1062 1063 18 1064
	0 1 2 108 1065 1066 7 22 1067 1068 222
	28 1 2 3 1069 1070 132 25 1071 8 1072
	28 1 2 22 19 1073 1074 1075 222 1076
	28 1 2 22 46 1077 1078 156 258 222 1079
	28 1 2 19 1080 210 257 221 222 1081
	28 1 2 19 22 46 1082 1083 199 1084 1085
	28 1 2 1086 404 1087
	28 1 2 958 1088 199 1075 222 1089
	28 1 2 3 22 19 46 1090 1091 1092 1093 8 376
	28 1 2 3 22 46 19 1094 1095 235 1096 1034 1097
	28 1 2 3 22 46 1028 1098 65 1099 8 1100
	0 1 2 19 1101 1102 1103 7 222 1104
	28 1 2 19 75 76 1105 222 1106
	28 1 2 19 1107 1108 1109 268 200 1110
	0 1 2 95 1111 1112 1113 7 185 1114
	0 1 2 3 19 22 1115 1116 91 1117 7 8 1118
	0 1 2 22 46 19 1119 48 1120 1103 7 38 1121
	0 1 2 19 1122 76 1123 1124 200 7 38 1125
	0 1 2 75 1126 199 494 7 222 1127
	28 1 2 19 1128 1042 1123 268 200 1129
	28 1 2 19 958 1130 1131 272 222 1132
	0 1 2 14 96 1133 1134 175 1135 7 185 1136
	28 1 2 3 22 46 1137 1138 287 1139 8 1140
	28 1 2 3 22 19 46 1141 1142 1143 1144
	28 1 2 19 22 1145 1146 38 1147
	0 1 2 3 19 1148 1149 1150 485 7 8 1151
	0 1 2 3 19 1152 1033 6 7 1034 1035
	0 1 2 19 22 46 1153 1154 1155 7 38 1156
	28 1 2 3 1157 1158 395 1093 1159 8 1160
	28 1 2 3 19 1161 86 1099 8 1162
	28 1 2 3 19 1163 888 1164 8 1165
	0 1 2 3 108 1166 7 1167 1168 1169 8
	0 1 2 108 109 1170 271 7 19 142 1171 222
	0 1 2 3 10 1172 7 14 1173 1174 1175 18
	0 1 2 108 109 1176 494 7 1177 1178 222
	28 1 2 19 1179 1180 1181 221 1182 1087
	28 1 2 3 19 1183 1099 8 1184
	28 1 2 19 1185 1186 222 1187
	0 1 2 3 108 1188 204 7 19 1189 1190 91 8
	28 1 2 3 19 22 1191 1054 6 8 1192
	28 1 2 19 22 1193 1194 212 1195
	0 1 2 3 19 1196 1197 1198 7 1034 1199
	28 1 2 14 96 1200 1201 175 1202 185 855
	28 1 2 3 19 1191 1203 91 1139 8 1204
	28 1 2 75 1205 1206 222 1207
	28 1 2 3 1208 1209 1210
	0 1 2 10 11 1211 7 14 96 95 1212 1213 99 1113 185
	28 1 2 19 22 1214 1215 422 1216 1217
	28 1 2 3 22 1218 81 1030 8 9
	28 1 2 3 22 46 1219 86 132 1220 8 1221
	28 1 2 19 22 1222 1223 156 1224 1182 38 1225
	28 1 2 3 19 1226 1227 132 25 1228
	0 1 2 3 95 1229 1230 1231 7 1232
	28 1 2 1233 1186 1206 1087
	28 1 2 1234 1235 185 1236
	0 1 2 3 22 23 383 236 7 8 1237
	28 1 2 22 46 1238 1239 708 1216 222 1240
	0 1 2 1241 1068 156 494 7 222 1242
	28 1 2 22 46 19 1243 742 257 200 222 1244
	28 1 2 19 1245 1246 1247 1084 1248
	28 1 2 19 1249 1250 222 1251
	0 1 2 3 108 1252 7 19 1253 1254 91 522 8
	0 663 33 34 3 14 96 95 1255 1256 388 696 7 1257
	28 33 34 1258 1259 117 1260 1261
	28 33 34 22 46 1262 1205 708 38 1263
	0 29 1 3 22 19 46 1264 1265 521 42 7 8 1266
	28 29 1 35 1267 708 1268 1269
	28 33 34 164 1270 1271 1272 629
	28 94 1 95 1273 1274 1275 185 1276
	0 33 34 19 865 1277 220 7 1278
	28 29 1 3 19 352 1116 91 722 8 1279
	0 45 33 34 19 22 46 1280 1281 156 50 7 1282
	0 29 1 19 1241 1283 257 7 1284
	28 33 34 22 19 1073 143 277 222 1285
	0 29 1 3 108 785 7 1286 1287 395 8
	28 94 1 14 96 1288 1289 117 348 185 1290
	28 33 34 3 1291 86 132 92 1292
	0 29 1 108 1293 161 7 1294 1295 71 1296
	28 45 29 1 3 1297 1298 395 83 32
	28 167 1 274 19 22 1299 1300 199 161 418 1301
	28 33 34 19 1302 1303 257 277 1304
	0 29 1 3 19 1305 1197 91 7 1306 1307
	28 167 1 274 22 46 1308 1309 1310 278 1311
	28 29 1 19 1312 161 1313
	0 29 1 3 19 22 46 1314 1315 132 7 1316
	28 45 33 34 403 1317 199 50 162 1318
	28 60 61 62 3 19 1319 1320 92 359 1321
	0 94 1 95 1322 1323 99 1324 7 1325 855
	0 33 34 19 865 1326 220 147 7 1327
	0 33 34 3 1069 383 92 7 8 1328
	28 29 1 3 22 46 1329 1095 287 1034 1330
	0 33 34 3 482 1331 66 7 1034 450
	0 29 1 22 46 19 1332 1333 220 7 1334 1335
	0 29 1 3 19 22 46 1028 1098 1336 7 8 1337
	0 33 34 22 46 19 1338 1339 220 7 1087
	0 33 34 3 22 1218 81 384 7 1144
	0 29 1 3 1340 671 395 684 7 8 1341
	0 33 34 3 10 11 1342 7 1343 1344 580 1345
	0 33 34 108 109 881 7 22 46 1045 1346 199 147 38
	28 663 94 1 3 1347 1348 696 18 1349
	0 550 1 556 3 1350 1351 293 7 1352
	28 33 34 3 1319 1353 384 8 1354
	28 33 34 3 19 1305 1197 1355 8 1356
	28 33 34 3 19 22 46 23 1357 132 1358 1359 1360
	28 33 34 865 1361 1362 37 1363
	0 45 60 61 62 3 19 1364 1365 83 7 1366 1367
	28 29 1 3 22 46 1368 1369 395 1370 1371 1034 1330
	28 29 1 3 19 1372 1373 91 688 1034 1374
	0 33 34 1111 1259 117 282 7 1375 1376
	28 33 34 3 14 1377 1378 1379
	0 29 1 19 22 1380 1381 150 7 1382
	28 33 34 3 95 14 96 504 1383 190 1384 1385 1386
	0 33 34 10 11 114 7 95 1387 1388 99 185
	0 29 1 3 108 109 1389 7 1189 1390 395 1391
	0 33 34 3 108 109 1392 92 7 1393 1394 132 1395
	0 33 34 10 11 1396 7 14 96 1397 1398 1399 118 1400
	0 33 34 3 95 1401 1402 7 1403 1404
	0 29 1 3 19 22 46 1028 1098 65 170 7 1405
	28 33 34 19 22 46 1406 1407 199 1408 312
	28 29 1 3 1305 1168 1409 42 8 1410
	28 29 1 19 1101 1411 1412
	0 29 1 3 19 482 1190 91 7 1306 1413
	28 33 34 3 22 1414 383 1358 1415 1416
	0 33 34 3 95 1417 1418 1419 7 18 129
	28 29 1 3 22 19 46 1264 1265 521 1391 1420
	0 33 34 3 19 1421 683 1422 384 7 44
	0 94 1 10 941 100 7 907 1423 329 1325
	0 45 33 34 3 108 587 7 22 46 1424 1425 132 8
	28 29 1 3 482 1369 42 1426
	0 29 1 108 109 1427 7 1177 1428 199 575 222
	0 45 29 1 108 109 1427 7 22 46 1429 1430 156 38
	0 33 34 3 95 1417 1431 1432 580 7 18 1433
	0 33 34 95 1258 1434 571 7 1435 1436
	0 33 34 1101 1186 875 7 222 1437
	0 663 94 1 164 1438 175 942 7 1439 1440
	0 94 1 1258 1441 329 348 7 1442 433
	28 1 2 3 95 1443 1444 388 1049 13 248 1445
	28 1 2 19 1179 1446 1224 363 1447
	28 1 2 3 14 96 1448 1449 190 1209 248 1450
	0 1 2 3 19 22 46 1451 1452 1453 522 7 21
	28 1 2 3 1454 1455 132 6 8 1456
	28 1 2 22 46 1077 1205 1457 253 1458
	0 1 2 1459 1446 156 268 7 222 1460
	28 1 2 22 46 1461 1462 71 253 1463
	28 1 2 22 1464 404 258 363 1465
	28 1 2 196 3 1466 1467 205 1468
	28 1 2 19 1469 256 258 222 1470
	28 1 2 14 95 1471 1472 1473 1474 1475 855
	28 1 2 196 3 1305 1476 65 522 205 1477
	28 1 2 22 46 19 1478 742 1479 480 363 1480
	28 1 2 3 1481 1455 132 205 1482
	28 1 2 1483 1484 175 1113 1485 855
	28 1 2 196 19 22 1486 1068 268 1487
	28 1 2 196 19 1488 1489 1490 221 1491
	28 1 2 95 1492 1493 1202 1494
	28 1 2 3 22 19 23 1265 25 205 1495
	28 1 2 196 1496 1497 156 494 530 253 1498
	28 1 2 1499 70 253 1500
	28 1 2 1501 1042 199 1075 1502
	28 1 2 19 35 1503 1504 1066 253 1505
	28 1 2 196 3 19 1506 1507 1508 205 325
	28 1 2 19 22 1509 1510 156 1511
	28 1 2 19 1512 1194 1513
	28 1 2 196 19 22 1514 404 1124 530 1515
	28 1 2 22 46 1073 1516 156 1075 253 1517
	28 1 2 19 1518 1519 1247 1520 253 1521
	28 1 2 3 19 22 46 1522 1095 1523 25 231 1524
	28 1 2 22 19 1525 1526 1124 253 1527
	28 1 2 3 19 22 46 1528 1054 395 236 231 1529
	28 1 2 196 19 22 46 1073 251 156 1103 253 1530
	28 1 2 19 1531 779 1490 1216 1532
	28 1 2 3 19 1069 1533 229 205 1534
	28 1 2 95 14 1535 1536 1537 1475 1538
	28 1 2 1539 1540 708 222 1541
	28 1 2 19 1542 1497 1181 1250 38 1543
	28 1 2 3 19 22 1544 1369 395 25 8 1545
	0 1 2 3 95 14 1546 1547 1548 1549 7 1550
	28 1 2 3 95 14 96 1551 126 388 1552 18 1553
	28 1 2 19 22 46 1554 1555 156 1556
	28 1 2 19 1557 1558 1120 1206 1110
	28 1 2 3 22 46 19 1559 1095 91 8 1560
	28 1 2 3 19 22 1561 683 91 522 8 1562
	0 1 2 3 1563 86 1220 7 8 1564
	0 1 2 1565 1566 71 268 7 222 1567
	0 1 2 3 19 1568 1569 1570 1139 7 1228
	28 1 2 196 3 1571 1572 132 237 205 1573
	28 1 2 3 22 46 1574 447 1575 1576 8 1577
	0 1 2 1578 1579 156 7 38 424
	28 1 2 196 3 1580 86 132 6 375 205 1581
	28 1 2 19 22 1582 210 708 1182 253 1583
	28 1 2 3 19 1584 1585 132 1139 1586 1034 1587
	0 1 2 3 22 19 46 1588 1589 1143 1099 7 1034 325
	28 1 2 196 3 19 1590 1591 1592 1220 205 1593
	28 1 2 196 3 19 1594 1595 1143 231 325
	0 1 2 19 1596 1597 494 7 1598
	0 1 2 19 22 46 260 1599 199 7 222 1600
	0 1 2 3 19 1601 1602 1603 25 7 1604
	28 1 2 22 46 19 1073 1516 257 268 200 253 1605
	0 1 2 1606 1186 1607 7 222 424
	28 1 2 95 14 97 1608 1609 1485 1610
	28 1 2 3 19 22 46 1611 1612 1613 229 1614
	28 1 2 22 19 1615 1616 494 253 1465
	0 1 2 19 1617 1224 7 222 1618
	28 1 2 3 1305 1619 205 1620
	28 1 2 95 14 1621 1622 1202 1623
	28 1 2 1624 1625 1626 222 424
	0 1 2 3 1627 1369 395 6 7 8 1628
	28 1 2 3 19 22 1218 1629 1139 1630 205 1631
	28 1 2 196 3 1632 375 205 1633
	28 1 2 3 1634 383 522 1144
	28 1 2 1635 1066 363 1636
	28 1 2 196 3 19 22 1637 1638 205 1639
	28 1 2 196 3 19 22 46 1640 1641 1143 448 375 205 1642
	28 1 2 1643 1644 175 1202 537 1485 1645
	28 1 2 3 22 46 19 1646 1647 1648 1117 231 93
	28 1 2 243 3 95 244 1649 1549 248 1650
	28 1 2 19 22 46 1651 742 1652 253 1653
	28 1 2 196 3 1654 1655 1656 231 1097
	28 33 34 3 19 1657 1116 91 92 8 1658
	28 29 1 196 19 1659 210 417 575 1660
	0 94 1 14 95 1661 1662 7 1663 629
	28 33 34 243 95 1664 1665 1666
	28 94 1 3 14 96 1667 1668 246 1669 248 1670
	28 29 1 1671 70 71 575 1672 38 1673
	28 33 34 196 3 22 46 1674 1675 65 1358 231 1354
	0 29 1 1676 1677 708 656 7 1678 1679
	0 33 34 3 19 332 1190 521 7 1680 1681
	28 94 1 95 14 96 1682 1235 117 176 1683
	28 33 34 19 1684 1685 867 38 1686
	28 29 1 3 1191 86 688 205 1687
	28 33 34 243 3 95 14 96 1688 1689 388 1690 1691
	28 33 34 22 46 1073 48 708 1692 1693
	28 29 1 3 19 1694 1695 91 170 773 231 1573
	28 33 34 3 1696 1697 395 1698 901
	0 94 1 14 96 1699 1700 175 1275 7 1701 518
	0 29 1 3 1563 86 7 289 1702
	28 33 34 3 1703 1054 395 1704 1705
	0 663 33 34 95 346 1665 942 7 185 1706
	0 33 34 3 22 46 19 1707 1315 521 384 7 8 1708
	28 94 1 243 3 1709 1710 190 1711 1712
	28 29 1 1713 342 343 253 279
	28 29 1 22 46 1714 1715 71 161 1716
	28 45 33 34 196 3 1590 1717 395 83 231 1718
	28 45 29 1 196 1719 1720 708 50 1660
	28 94 1 243 14 96 1721 1722 117 1275 1475 855
	28 29 1 19 22 313 1723 161 38 495
	0 33 34 3 1724 1649 297 580 7 1725
	0 29 1 3 19 1726 1116 91 138 7 1727
	28 33 34 19 1728 1729 220 681 363 1263
	28 45 29 1 3 19 22 46 1730 1095 395 83 1034 1731
	28 33 34 3 19 1732 1733 521 66 205 1734
	0 33 34 1735 1736 338 7 1737
	0 45 29 1 19 1738 1739 257 7 222 428
	0 33 34 1740 1741 175 118 7 1742
	28 33 34 1743 404 199 147 1327
	0 33 34 218 1088 199 277 7 222 304
	0 663 94 1 1744 1745 175 942 7 1746 1747
	28 663 377 1 556 3 14 96 1748 1749 297 1750 1751 1752
	28 29 1 3 19 22 214 86 1391 1753
	28 29 1 3 1754 383 722 1034 1755
	0 377 1 556 3 95 14 1756 1757 187 7 1758 1759
	28 29 1 3 19 1563 671 91 1760 8 1761
	28 33 34 196 1719 1762 156 1763
	28 33 34 3 19 22 46 1764 1765 1766 1034 1767
	0 45 29 1 19 1768 1769 220 7 1770 1771
	0 29 1 3 1772 1773 395 684 7 1774
	28 33 34 3 19 22 1775 1776 374 205 1777
	0 33 34 3 14 96 1778 1174 1779 7 1780
	28 33 34 196 3 19 22 1781 1782 521 66 205 1783
	28 94 1 14 96 1784 1201 1785 1786
	0 33 34 3 95 1787 1788 128 7 195 129
	28 33 34 3 332 1190 1789 1790 8 1658
	0 29 1 19 1791 1792 257 157 7 38 1793
	28 94 1 3 1794 1795 1669 1796
	28 45 33 34 3 1797 1798 132 83 231 1799
	28 29 1 3 22 46 1219 1800 1801 673 231 1341
	28 29 1 196 19 1802 779 199 58 1803
	28 29 1 22 46 1804 1805 71 575 363 1806
	0 33 34 19 1807 1808 220 147 7 1087
	0 33 34 3 22 285 1809 7 1810
	28 29 1 3 1811 671 1812 231 675
	28 29 1 22 46 1813 1814 708 343 1296 424
	28 29 1 3 19 22 1815 1190 91 1816
	28 33 34 378 1817 175 1818 1819
	28 33 34 19 22 1820 256 37 681 38 1821
	0 45 29 1 19 1822 1823 50 7 1824 1825
	0 45 29 1 3 19 1627 447 1826 7 1827 1828
	28 351 1 274 196 19 1829 1830 150 530 1831 1832
	0 33 34 22 46 1833 1834 199 7 38 1835
	0 663 94 1 3 95 1836 696 7 18 1837
	28 33 34 22 1838 404 307 38 1839
	28 33 34 3 14 96 1840 1841 190 389 1842 1843
	28 33 34 3 19 1844 1033 132 726 1034 1845
	28 33 34 3 22 46 533 1095 287 358 231 1846
	0 45 29 1 22 19 260 1847 50 7 1848
	0 33 34 3 19 1849 1197 366 7 8 1337
	0 33 34 1850 1851 199 72 7 222 1852
	28 167 1 274 196 19 22 1853 1854 157 1855 637
	28 29 1 22 1651 1723 150 363 279
	0 94 1 1856 1857 184 7 185 1858
	28 33 34 196 22 46 1859 1068 1860 405 530 253 1861
	28 29 1 19 1862 256 257 1863 1864
	0 29 1 19 301 779 220 7 1770 124
	28 29 1 196 3 19 1865 1866 91 1867
	28 29 1 19 22 46 1868 1869 708 150 51 38 1870
	28 33 34 1539 1267 708 37 38 1871
	28 33 34 22 46 1714 1872 1873 72 1874
	28 33 34 19 22 1875 1876 1877 222 495
	28 94 1 3 95 14 96 1878 1879 297 187 1880
	28 550 1 326 95 378 1881 1882 1883
	28 29 1 3 22 46 1884 1885 132 1760 8 1886
	28 33 34 196 3 22 1887 383 92 375 1888
	0 29 1 3 19 1889 1890 91 1891 7 8 498
	28 33 34 22 46 1892 1893 199 147 1894
	28 33 34 19 1895 1896 1877 277 38 1285
	28 663 33 34 3 95 1897 1898 696 195 1899
	28 1 2 3 22 46 1900 1054 395 236 1901
	28 1 2 196 19 22 1902 1903 268 530 438 1904
	28 1 2 1905 1042 1906 438 428
	28 1 2 243 3 14 1907 1649 1908 668 543 1909
	28 1 2 196 3 19 1910 1197 91 513 1911
	28 1 2 19 1912 1913 708 271 1914 490 1915
	28 1 2 196 19 1916 1917 480 490 1918
	28 1 2 3 19 1919 671 1523 1220 449 376
	0 1 2 3 22 46 19 1920 1921 91 1117 7 486 723
	28 1 2 19 22 46 1804 1922 1923 258 438 1924
	28 1 2 196 3 22 1925 1926 25 375 486 93
	28 1 2 19 1927 219 220 494 1928
	28 1 2 196 19 1929 1930 156 1206 530 710 1931
	28 1 2 1932 1933 199 490 1498
	28 1 2 196 19 1934 1935 708 530 490 1936
	28 1 2 196 3 1937 1938 1939 475 1940
	28 1 2 196 19 1941 804 1942 438 1943
	28 1 2 196 19 1719 1944 1945 1946
	28 1 2 196 22 46 1947 1068 156 1948 530 438 419
	28 1 2 196 19 22 46 1949 1950 708 480 490 1951
	0 1 2 108 109 1952 1066 7 22 46 1067 1953 708 423
	0 1 2 196 3 19 1954 1190 287 7 1955
	28 1 2 196 3 22 202 1467 1656 524 1956
	28 1 2 196 22 46 1957 1958 156 1124 1959
	28 1 2 22 46 1651 1960 708 743
	28 1 2 196 3 19 22 1961 1962 1963 1964 1965
	28 1 2 196 3 19 22 46 1966 1967 1603 1220 449 1968
	28 1 2 196 22 1969 1970 212 490 1971
	28 1 2 19 22 46 1972 404 1973 423 1974
	28 1 2 3 1961 1975 1976 1977
	28 1 2 196 3 19 22 46 1028 1978 521 1979
	28 1 2 196 3 19 1980 671 1981 470
	28 1 2 196 19 1982 1950 438 1983
	0 1 2 3 95 14 1984 1898 1985 7 1986
	0 1 2 19 803 1074 1224 7 423 1987
	28 1 2 3 1988 447 65 1117 513 1989
	28 1 2 3 1990 1033 1991 1992
	28 1 2 3 22 46 19 1028 1993 521 1576 524 376
	28 1 2 243 3 95 14 1994 1995 1985 543 1996
	28 1 2 196 1997 871 221 490 1998
	28 1 2 196 3 19 1703 687 132 6 524 1999
	28 1 2 3 19 22 2000 131 132 1030 512 475 2001
	28 1 2 22 46 2002 48 2003 1216 2004
	28 1 2 3 14 96 95 1984 2005 2006 2007 2008
	28 1 2 196 3 19 2009 1733 1143 1099 375 2010
	28 1 2 196 19 2011 1739 257 1124 423 2012
	28 1 2 243 2013 2014 175 1202 444 432 2015
	28 1 2 3 19 2016 2017 2018 2019
	28 1 2 196 3 19 2020 937 91 1656 524 901
	28 1 2 22 46 2021 742 199 221 2022 438 711
	0 1 2 2023 404 494 7 2024
	28 1 2 3 22 19 46 2025 1116 2026 513 2027
	28 1 2 19 2028 2029 2030 807 1498
	28 1 2 19 75 143 1075 438 2031
	28 1 2 19 22 2032 2033 2034 807 2035
	28 1 2 196 19 2036 1597 1224 530 710 1543
	28 1 2 19 2037 143 220 494 807 2038
	28 1 2 196 22 2039 1068 262 438 2040
	28 1 2 3 95 14 1047 2041 297 508 1996
	28 1 2 3 1047 2042 297 542 460 2043
	28 1 2 22 46 1073 2044 71 1066 2045
	28 1 2 95 2046 2047 99 1113 445 621
	28 1 2 196 19 22 2048 2049 422 480 438 2050
	28 1 2 196 19 22 2051 2052 807 2053
	28 1 2 3 19 1961 2054 132 456 674 2055
	28 1 2 19 607 1739 1131 212 710 2056
	28 1 2 3 19 22 2057 1190 395 236 674 2058
	28 1 2 196 3 19 2059 2060 522 475 2061
	28 1 2 3 19 22 46 2062 2063 2064 2065 524 2066
	28 1 2 3 482 1190 2067 1586 524 2068
	28 1 2 1080 210 708 240 438 2069
	28 1 2 3 95 2070 2071 190 459 460 1060
	28 1 2 22 46 1077 2072 71 807 1852
	28 1 2 196 22 46 2073 2074 156 1066 200 490 952
	28 1 2 2075 1068 1520 423 1480
	28 1 2 19 2076 2077 199 1066 807 1931
	28 1 2 3 2078 81 287 1220 524 2079
	28 1 2 196 2080 1088 156 2081 423 2082
	28 1 2 3 19 2083 1168 132 524 2084
	28 1 2 196 3 19 22 46 2085 2086 91 1099 524 2087
	28 1 2 3 19 2088 1116 2089
	0 1 2 3 2090 2091 132 236 7 486 232
	28 1 2 19 2092 1446 156 480 490 2093
	28 1 2 3 22 46 23 2094 287 2095 475 1410
	28 1 2 19 2096 76 156 268 438 2097
	28 1 2 95 14 2098 2099 1537 1473 854 1538
	28 1 2 3 2100 86 1220 674 232
	28 1 2 2101 210 199 438 2102
	28 1 2 19 2103 256 257 1520 438 2104
	28 1 2 3 19 352 2105 91 449 2106
	28 1 2 3 95 14 96 504 963 2107 508 2108
	28 1 2 196 3 2109 2110 768 2111 524 2112
	28 1 2 3 19 2113 2114 521 6 524 2115
	28 1 2 196 19 22 2039 2116 2117
	28 1 2 243 95 14 2118 2119 175 1113 517 2120
	28 1 2 196 3 22 19 2121 1890 25 375 524 1799
	28 1 2 3 19 1305 1158 395 25 2122
	28 1 2 75 2123 438 1311
	28 1 2 196 19 2124 2125 1520 530 490 781
	28 1 2 3 19 22 766 2126 132 1096 674 2127
	0 1 2 196 108 109 2128 7 22 46 2129 2130 2131 258 423
	0 1 2 3 108 2132 7 19 2133 2134 25 449
	28 1 2 196 22 46 2135 2136 2137 466 1946
	28 1 2 196 22 2138 2139 221 2140
	0 1 2 634 404 1124 7 423 2141
	28 1 2 3 2142 903 287 449 2143
	28 1 2 3 22 2144 1040 2145 2146
	28 1 2 3 14 96 1984 2147 2148 2149 508 2150
	0 1 2 108 109 2128 7 22 46 1045 1346 199 271 423
	28 1 2 243 14 2151 2152 2153 2154 2155 2156
	28 1 2 22 46 645 2157 2137 2158 438 2159
	28 1 2 22 46 2160 2161 2162 2163 2164 438 2165
	0 1 2 196 3 108 109 2166 236 7 22 46 2167 2168 395 486
	28 1 2 3 2169 131 1117 2170 674 901
	0 1 2 3 22 46 2171 1315 65 1117 7 449 901
	28 1 2 243 95 2172 2173 99 444 432 2174
	28 1 2 3 22 2175 2176 2177 524 2178
	0 1 2 14 96 2179 1741 2180 7 517 716
	28 1 2 2181 2182 199 1075 807 2183
	28 1 2 243 14 2184 2185 536 2186 432 2187
	28 1 2 2188 1665 432 716
	28 1 2 196 19 22 46 2189 2190 2191 494 530 2192
	28 1 2 243 3 14 2193 2194 2195
	28 1 2 196 3 22 46 2196 2197 395 1030 449 2198
	28 1 2 2199 1186 480 438 1636
	28 1 2 196 3 19 2200 1220 2201 375 2202
	28 1 2 3 19 22 2203 2204 65 25 2205 513 2127
	28 1 2 196 2206 1520 423 1527
	28 1 2 243 3 95 2207 2208 190 1552 2209 508 1060
	0 1 2 108 2210 7 2211 1930 156 1250 423
	28 1 2 3 22 46 23 2212 287 2213 2214
	0 1 2 196 108 2215 1520 7 2216 2217 199 531
	28 1 2 196 19 2218 2219 647 807 2220
	0 1 2 196 3 19 2221 2222 2223 2145 7 449 325
	28 1 2 3 22 46 19 2224 1315 2225 449 325
	28 1 2 3 2226 1331 1099 513 2227
	28 1 2 3 22 2228 383 229 449 525
	28 1 2 196 19 2229 2230 220 268 423 2097
	28 1 2 196 3 19 22 46 2231 2232 768 2233 524 2234
	28 1 2 19 2235 2236 811 438 2237
	28 1 2 3 22 2238 2239 513 2240
	28 1 2 3 19 2241 1116 2242 513 2243
	28 1 2 19 22 2244 2245 267 258 272 2246
	0 1 2 19 803 2247 2248 1948 7 423 2249
	0 1 2 3 19 22 46 2250 1054 395 1096 7 486 2251
	28 1 2 196 2252 2253 221 2254
	0 1 2 108 109 2255 7 1177 2256 156 1066 423
	0 1 2 3 10 11 2257 7 2258 2259 246 13 697
	0 1 2 3 108 2132 7 19 2260 2261 91 486
	28 1 2 3 19 2262 449 2263
	28 1 2 3 887 383 1117 513 2264
	28 1 2 22 2265 2266 1084 490 2267
	28 1 2 2268 2269 2270 2271 2155 2272
	0 1 2 3 22 19 2273 1265 7 2274
	28 1 2 243 3 95 2275 2276 1049 460 2277
	28 1 2 22 46 2278 2279 71 1520 2280 710 1263
	28 1 2 3 19 2281 2114 521 236 524 2282
	28 1 2 196 19 22 2283 2074 1520 2284 490 2285
	28 1 2 243 3 2286 2287 542 2288 1712
	28 1 2 3 4 383 522 449 2289
	28 1 2 3 95 14 2290 1649 13 508 2291
	28 1 2 196 3 19 22 46 2292 2293 1939 2233 524 2294
	28 1 2 196 3 2295 1197 65 229 375 524 2296
	0 1 2 196 3 108 2297 7 2298 787 65 230 375 449
	0 1 2 3 10 2299 2300 7 2301 1898 543
	0 1 2 108 109 1427 7 2302 2303 221 531
	28 1 2 196 3 19 2304 2305 91 1586 475 2306
	0 1 2 196 19 22 2307 1186 530 7 423 2308
	28 1 2 3 2309 1898 1063 543 1909
	28 1 2 2310 2311 175 1202 1474 715 2312
	28 1 2 196 19 2313 2314 1250 438 2315
	28 1 2 3 19 22 46 2316 2317 2064 2111 2318 2319
	28 1 2 243 3 2320 2321 508 2322
	28 1 2 196 22 2323 1186 1075 530 438 1263
	28 1 2 3 14 504 2324 2300 2325
	28 1 2 196 2326 1068 156 268 263 530 531 2327
	28 1 2 2328 1186 1075 423 279
	28 1 2 3 19 2329 383 513 1337
	28 1 2 196 3 22 46 2330 2331 287 375 524 1330
	28 1 2 3 2332 383 449 1593
	28 1 2 243 2333 1665 432 433
	28 33 34 2334 2335 71 307 710 897
	28 33 34 14 96 95 2336 2337 2338 2339 2340
	28 29 1 22 46 2341 2342 2137 2343 438 2344
	0 29 1 108 109 2345 657 7 2346 2347 199 150 423
	28 33 34 2348 2349 2350 2351 2352 2353
	0 94 1 14 96 2354 2355 117 2356 7 2357 2358
	28 29 1 196 3 19 2359 1116 375 904 2360
	28 45 33 34 19 2075 2361 162 2362
	28 663 94 1 243 3 95 2363 2364 190 913 2365
	28 60 61 274 2366 2367 199 277 2368
	28 33 34 196 3 19 2369 759 1963 2370 2371 524 2372
	28 33 34 196 3 19 2059 1116 2373 2374
	28 33 34 3 19 902 1197 91 2375 2376
	28 29 1 19 2377 493 2378 575 531 2379
	28 351 1 62 3 19 766 2380 768 2381 2382
	28 29 1 196 3 19 2383 1116 684 375 513 2384
	28 33 34 3 19 2385 2386 91 2387
	28 94 1 3 95 2388 1418 2389 543 129
	28 94 1 95 2390 2391 2392 854 2393
	0 33 34 95 712 347 99 7 2394 2395
	28 29 1 196 19 22 46 2283 2396 71 756 2397
	28 94 1 3 95 2398 2399 2288 1691
	28 60 61 274 196 19 2400 2401 147 2402 781
	0 29 1 196 3 19 22 46 2403 2404 521 7 486 367
	28 29 1 22 46 19 1073 48 2405 438 869
	28 29 1 3 19 2406 1890 1760 449 685
	28 33 34 3 22 46 2407 2408 132 2409
	28 29 1 3 2410 1197 395 170 524 2411
	28 33 34 196 3 22 46 2412 2413 768 2414 524 2415
	28 33 34 2416 2417 175 118 2418 517 2340
	0 33 34 2419 2420 708 7 423 1311
	28 29 1 22 46 2160 2421 2422 710 2423
	28 45 33 34 19 22 2424 1068 50 2425 2249
	28 33 34 196 2426 1205 37 490 269
	28 663 94 1 3 2427 2428 696 669
	28 33 34 196 3 22 19 46 2429 2430 521 384 2431 723
	28 33 34 19 1101 795 338 438 1936
	28 33 34 3 2432 2433 799 2434 2435 801 2436
	28 29 1 19 2437 2438 220 161 710 2439
	28 29 1 196 3 19 2440 2441 2442 2443 475 2444
	28 29 1 196 22 46 2445 2446 2447 2448 807 2449
	28 33 34 243 3 95 14 2450 2451 246 389 2452 2453
	28 29 1 1241 404 199 2454 2455
	0 33 34 22 19 46 2456 2457 220 7 423 1852
	0 29 1 196 19 2458 2459 257 609 7 531 2460
	28 29 1 196 19 2461 2462 2463 710 424
	28 29 1 196 22 46 2464 1950 708 709 2465
	28 33 34 3 2466 81 287 66 674 376
	0 94 1 10 2467 7 2468 1259 117 348 517
	28 45 29 1 3 22 46 2469 2470 395 486 325
	28 33 34 22 46 2471 2472 199 710 1527
	28 33 34 3 19 2473 1190 91 1358 449 487
	28 29 1 22 19 2474 143 490 2475
	28 33 34 19 22 2476 143 307 681 2477
	28 33 34 95 2478 2479 175 118 2480 2481
	28 33 34 3 19 2482 2483 395 1790 2484
	28 33 34 3 22 46 2485 2486 65 726 513 774
	28 33 34 3 19 766 1190 132 92 2487
	28 29 1 196 19 2488 1074 150 531 2489
	28 377 1 326 95 2490 2491 1324 2492 629
	28 33 34 3 22 46 19 1028 1993 521 726 524 1410
	28 29 1 19 2493 2494 464 817 438 2495
	28 33 34 14 96 2496 2497 2498 2499
	28 33 34 95 2348 2500 2501 2502 854 2503
	28 33 34 196 3 2504 687 92 2274
	28 45 29 1 22 2505 2506 2507 438 2508
	28 45 29 1 2509 2510 50 2511
	28 33 34 3 19 2512 1116 91 674 93
	28 29 1 3 19 22 2513 2514 287 170 674 2515
	28 94 1 243 3 95 244 2516 388 1669 460 2277
	28 94 1 2517 1259 175 2155 518
	28 29 1 196 19 2518 2230 150 423 2519
	28 29 1 3 2520 1369 395 684 674 774
	28 29 1 196 2521 2522 464 2343 2523 807 2344
	28 33 34 243 3 95 14 96 2524 2525 190 2526 2527
	28 33 34 19 2528 256 307 710 1335
	28 33 34 196 3 19 2529 1116 91 375 2530 2531
	28 33 34 19 2532 256 338 2533
	28 29 1 3 19 22 2534 1116 91 170 2535
	28 33 34 243 2536 2537 175 330 715 2340
	28 33 34 3 2226 452 395 836 2538
	28 29 1 3 19 22 887 2539 768 2540 475 2541
	28 94 1 95 14 96 2542 2543 329 100 445 179
	28 33 34 3 2544 2545 2546 2547
	28 45 29 1 196 3 19 2548 1116 91 83 375 674 2549
	28 29 1 196 3 2440 2550 768 2551 2214
	28 33 34 196 544 2552 708 307 531 2553
	28 29 1 196 19 2554 1088 780 150 530 2555
	0 33 34 243 10 2467 7 14 2556 2185 330 432
	28 29 1 22 19 2557 256 58 122 2558
	28 33 34 2559 2560 2561
	0 33 34 3 766 1369 358 7 449 232
	28 33 34 196 3 2562 2563 132 92 449 774
	0 94 1 3 95 2564 2565 2566 2567 7 697 698
	28 663 33 34 243 14 2568 1665 942 444 715 2569
	0 94 1 243 10 11 2570 7 14 96 2571 2572 2573 2574 432
	0 29 1 607 404 51 7 2575 2576
	28 94 1 95 2577 2578 117 2356 2155 2481
	28 33 34 19 2579 2580 156 147 2581
	28 33 34 3 95 2582 2583 388 2584 2585
	28 94 1 243 95 14 96 2586 2587 2588 2589 2155 2590
	0 33 34 2591 2592 708 277 7 2593
	28 33 34 3 2594 2595 2596 92 475 1846
	28 33 34 243 3 2597 2598 2599 2600 460 2601
	28 94 1 243 2602 2603 175 176 2604 716
	0 33 34 3 19 22 2605 1116 2606 7 486 2607
	0 29 1 3 108 109 2608 171 7 22 46 2609 2610 287 486
	28 60 61 326 14 2611 2612 282 2613
	28 94 1 3 95 2614 2615 2616
	28 94 1 3 2617 2598 799 2618 2619
	28 29 1 196 2620 2621 199 343 530 490 2622
	0 45 33 34 196 3 22 46 2623 2624 132 83 7 486 1354
	28 94 1 3 14 96 2625 2626 190 592 2288 2627
	28 33 34 196 2628 2629 156 2630 2631
	28 33 34 1241 1205 708 2632 2633
	28 29 1 3 2634 2635 1939 2636 2637
	0 29 1 196 108 2638 7 19 2639 2640 220 58 423
	28 29 1 22 2641 404 150 2642
	28 94 1 243 3 95 2643 2644 187 2288 2645
	28 33 34 196 1719 1186 338 531 952
	28 33 34 196 19 22 46 2646 2647 501 2648
	28 33 34 2649 2650 199 307 2651
	0 33 34 243 10 11 2570 7 95 2652 2653 2654 444 517
	28 33 34 3 95 2655 2656 388 964 697 2657
	0 94 1 2658 2659 2660 100 7 2661
	28 663 33 34 243 3 14 96 2662 2663 2148 2435 2664
	28 94 1 243 3 2665 2071 190 668 2666 2667
	28 60 61 274 22 46 1957 2668 156 277 2669
	28 33 34 3 22 1028 383 704 2670 2671
	28 351 1 274 1101 2672 2673 2674 2675
	28 33 34 243 3 95 14 96 2676 2677 297 841 668 2007 2678
	28 94 1 95 14 96 2679 2680 329 348 2155 2681
	0 33 34 3 108 785 7 19 786 643 91 449
	28 29 1 2682 404 199 2683 2684
	0 33 34 196 3 19 2685 2686 1790 375 7 2687
	28 29 1 196 2532 2688 156 161 2689 490 1311
	28 33 34 243 3 95 2544 2690 2148 604 2691 2692
	28 33 34 19 35 795 307 2693
	0 33 34 2694 2695 71 72 7 2696
	28 29 1 3 19 2697 899 395 288 449 2698
	28 29 1 19 22 46 645 2699 2700 2701 2702
	28 45 33 34 3 902 2703 395 2704
	28 29 1 3 22 46 19 2238 2705 91 1370 904 2706
	28 94 1 2348 2707 854 2708
	28 45 33 34 2103 404 2709 423 399
	28 33 34 2710 2711 199 438 428
	28 29 1 196 19 22 645 2712 710 781
	28 33 34 19 22 46 2713 1922 257 405 531 2249
	28 33 34 3 19 2714 1533 91 66 2715 2716
	28 33 34 19 958 256 37 2717
	28 33 34 243 14 96 2718 2719 2588 2720
	28 45 33 34 3 19 2721 452 91 83 513 2722
	0 33 34 3 2723 2724 65 726 1415 7 2725
	28 663 94 1 243 95 2726 2727 99 735 715 2569
	0 33 34 3 19 2728 1890 91 92 7 2729
	0 94 1 95 2730 2731 1275 7 2732 855
	28 29 1 19 2733 2734 826 609 2735
	0 33 34 19 2334 615 220 2736 7 2737
	28 663 33 34 95 2348 2738 2501 2739 2740 2155 2741
	28 33 34 196 19 2742 2743 2744
	28 33 34 196 19 22 46 2745 2746 2747 531 1301
	28 33 34 2748 2749 199 2465
	0 33 34 3 2750 1455 132 92 7 2751
	28 29 1 196 3 22 19 46 2752 2060 521 1891 2753 2754
	28 33 34 196 19 2755 2756 501 2757 2693
	28 33 34 19 2758 1068 338 308 2759
	28 33 34 243 2760 2761 175 330 571 444 2762 2763
	28 33 34 3 22 46 2764 2765 287 92 2766
	28 33 34 3 19 22 130 1533 91 92 475 1767
	28 94 1 3 95 14 2767 2768 388 559 2769 2453
	0 29 1 3 2770 2771 132 7 2772 2773
	28 60 61 556 3 2774 2775 246 389 2776 2777
	0 29 1 196 3 108 109 2778 170 7 22 19 2779 2780 449
	28 33 34 3 2781 2782 2783 2784 475 2785
	28 33 34 22 46 2786 2787 71 277 490 2788
	0 33 34 10 941 585 7 95 2789 2790 432
	28 33 34 3 19 22 46 2791 2792 395 836 486 2793
	28 33 34 196 3 19 2794 2795 92 2796 1337
	28 29 1 196 19 2797 2798 2405 596 869
	28 33 34 19 1241 2799 220 307 531 2800
	28 45 33 34 2801 2506 2802 2803 2804
	28 45 29 1 3 19 2805 1116 91 2806 449 705
	28 29 1 3 766 2807 170 2808
	28 29 1 3 22 2809 81 138 486 1328
	28 94 1 14 2810 2811 2812 716
	28 45 29 1 19 1101 1186 50 2813
	28 33 34 196 19 22 1941 2814 199 147 490 495
	28 45 33 34 22 19 46 2815 2816 220 50 2817
	0 33 34 3 108 109 2818 7 22 46 2819 2820 132 1358 2821
	0 29 1 3 19 22 2822 86 132 170 7 449 2823
	0 29 1 196 3 19 22 2824 2825 395 7 2826 1767
	28 33 34 19 22 1338 2827 2828 2829
	28 94 1 14 97 2830 517 716
	28 33 34 19 22 2831 2236 811 2832 2833
	28 45 29 1 196 3 19 2834 2835 2836 2837 475 2838
	28 45 33 34 3 2839 2840 768 524 2841
	28 60 61 556 243 3 2842 2843 190 1402 2844 2845
	0 33 34 196 22 46 19 2135 2846 2847 875 530 7 2848
	28 33 34 3 95 2849 2850 388 697 2851
	28 29 1 196 3 2852 2853 2854 288 2766
	0 45 29 1 196 19 607 2230 50 7 531 597
	28 45 33 34 2855 1186 2533
	28 33 34 196 22 46 2856 2857 2137 2858 438 2859
	28 33 34 196 3 19 2860 2861 2862 2371 524 2863
	28 29 1 3 19 22 1920 2864 722 324 674 2865
	28 29 1 196 22 46 2866 2867 464 2868 2523 466 2869
	28 33 34 196 19 22 46 2870 2871 464 2802 2872
	28 29 1 22 46 1957 1068 2873 2874
	28 29 1 2875 1205 708 2463 2876 2877
	28 33 34 2878 2879 2880 2881 715 2882
	28 29 1 3 2883 2884 65 673 674 2885
	28 29 1 2886 70 343 490 2183
	28 29 1 3 2887 2888 287 722 2889 513 1718
	28 33 34 634 2890 464 2891 2254
	0 94 1 243 14 96 2892 2893 117 1275 7 432 621
	0 29 1 108 109 2894 7 19 2895 2896 220 150 423
	28 33 34 3 2897 2898 475 1687
	28 33 34 2899 2900 199 1408 710 2901
	28 29 1 196 3 1590 687 170 2902
	28 60 61 326 95 327 2903 175 2654 2904
	0 29 1 3 19 22 46 2238 2905 65 673 7 2906
	28 94 1 243 3 95 14 1047 2907 2908 2909 2453
	28 94 1 14 96 95 2910 2911 2912 2356 2913
	28 29 1 196 22 46 2914 2421 2915 609 530 423 2916
	0 60 61 62 3 2917 2918 132 92 7 2919 2920
	28 29 1 3 19 2921 2922 288 475 1330
	28 33 34 3 95 14 2923 2924 2925 2926
	28 33 34 3 1340 2927 727 524 93
	0 33 34 2928 2929 7 517 629
	28 29 1 865 2930 199 575 531 2931
	28 29 1 3 19 2932 2933 521 449 2934
	28 33 34 3 95 14 96 2935 2936 2937 389 2938
	0 33 34 243 3 10 11 2257 7 14 96 2939 2940 2941 668 543
	28 45 33 34 3 19 22 2942 383 726 789 486 2943
	28 167 1 62 3 19 2944 1365 521 1760 2945 2946
	28 29 1 3 22 46 2947 2948 2949 2950 2951 2952
	28 29 1 544 2953 343 531 869
	28 33 34 243 3 14 96 2676 2954 2955 1402 668 2288 2777
	28 33 34 3 22 46 2956 2957 2958 358 486 2959
	28 29 1 2960 2961 2962 150 490 869
	28 33 34 3 19 22 2963 383 92 674 2127
	28 29 1 196 2964 404 199 2689 530 2965 2966
	28 33 34 196 3 19 22 2967 383 375 2530 2968
	28 33 34 243 14 96 2969 1201 329 620 444 715 2970
	28 33 34 22 46 19 1073 2971 220 875 438 1121
	28 29 1 22 19 46 2972 143 220 150 807 869
	28 33 34 2973 2974 37 2975
	0 29 1 196 19 22 46 1949 2976 2977 157 7 423 1793
	28 33 34 243 2978 1259 175 620 444 517 855
	0 29 1 108 2979 7 2980 404 199 2981
	0 33 34 108 2215 277 7 2982 423
	28 33 34 243 3 2983 2984 2599 2985
	0 94 1 3 95 14 2544 1898 2986 7 543 2987
	0 33 34 108 109 2988 7 22 46 2989 2990 156 307 423
	0 29 1 22 46 2991 48 708 7 2992 2993
	0 29 1 2994 1186 161 7 423 2995
	28 33 34 3 95 14 2996 2997 2998 460 2999
	0 33 34 108 109 881 7 19 3000 3001 257 681 531
	28 33 34 14 95 96 3002 3003 3004 2654 3005
	28 29 1 3 3006 3007 132 170 524 2061
	28 33 34 3 95 3008 1898 389 508 3009
	28 29 1 19 3010 143 3011 150 423 3012
	28 33 34 544 1720 199 307 423 1335
	0 29 1 3 3013 447 3014 7 449 450
	28 29 1 3 19 3015 673 486 1097
	28 94 1 3 3016 3017 3018 460 3019
	28 94 1 14 3020 3021 3022 3023
	28 33 34 196 19 22 46 3024 143 3025 147 531 597
	28 29 1 196 19 3026 530 3027 3028
	28 29 1 19 3029 2343 807 3030
	28 29 1 3 3031 673 3032 513 3033
	28 33 34 3 95 3034 2526 3035
	28 33 34 3 3036 3037 132 836 3038 3039
	28 45 29 1 19 3040 3041 656 162 3042 3043
	0 45 29 1 22 2160 1186 50 7 423 2379
	28 29 1 1927 3044 156 656 596 3045
	28 33 34 243 95 14 3046 3047 99 620 3048
	0 33 34 196 108 2638 7 19 3049 256 257 307 423
	28 29 1 3 19 22 1191 1926 722 3050
	0 33 34 243 10 11 3051 2880 7 14 95 3052 3053 3054
	0 29 1 196 19 607 2629 220 609 3055 7 423 3056
	28 45 29 1 196 19 22 46 3057 3058 3059 50 545 3060
	28 33 34 3061 3062 708 307 3063
	28 33 34 196 3064 3065 199 423 3066
	28 94 1 95 14 97 2047 2356 3067
	28 29 1 1912 1186 161 710 1527
	0 33 34 634 1102 72 7 3068
	28 60 61 274 19 22 46 3069 3070 71 307 2402 3071
	28 33 34 3 14 3072 3073 389 543 859
	28 969 1011 971 977 978 974 998
	28 969 970 3074 977 978 974 998
	28 969 970 971 972 978 974 998
	28 969 970 971 977 978 974 3075
	28 969 1011 971 977 994 974 998
	28 969 970 971 972 994 974 998
	28 969 970 989 972 994 974 998
	28 969 970 971 972 973 974 998
	28 969 970 989 972 973 974 998
	28 969 1011 971 977 999 974 998
	28 969 1011 989 977 999 974 998
	28 969 970 3074 977 999 974 998
	28 969 970 993 977 999 974 998
	28 969 970 971 972 999 974 998
	28 969 970 989 972 999 974 998
	28 969 970 971 977 999 974 3075
	28 969 970 989 977 999 974 3075
	28 969 970 971 972 991 974 998
	28 969 970 989 972 991 974 998
	28 969 970 971 977 991 974 3075
	28 969 970 989 977 991 974 3075
	28 969 1011 971 990 978 974 998
	28 969 970 971 987 978 974 998
	28 969 970 971 987 997 974 998
	28 969 1011 971 990 994 974 998
	28 969 970 3074 990 994 974 998
	28 969 970 971 987 994 974 998
	28 969 970 971 990 994 974 3075
	28 969 970 971 990 999 974 3075
	28 969 970 971 990 991 974 3075
	28 969 1011 971 981 978 974 3076
	28 969 970 3074 981 978 974 3076
	28 969 970 971 3077 978 974 3076
	28 969 970 971 981 978 974 3078
	28 969 970 971 981 994 974 3078
	28 969 970 989 981 994 974 3078
	28 969 970 971 981 973 974 3078
	28 969 970 989 981 973 974 3078
	28 969 1011 971 981 999 974 3076
	28 969 1011 989 981 999 974 3076
	28 969 970 3074 981 999 974 3076
	28 969 970 993 981 999 974 3076
	28 969 970 971 3077 999 974 3076
	28 969 970 989 3077 999 974 3076
	28 969 970 971 981 999 974 3078
	28 969 970 989 981 999 974 3078
	28 969 970 971 3077 991 974 3076
	28 969 970 989 3077 991 974 3076
	28 969 970 971 981 991 974 3078
	28 969 970 989 981 991 974 3078
	28 969 1011 971 990 978 974 3076
	28 969 970 971 987 978 974 3076
	28 969 970 971 987 997 974 3076
	28 969 970 971 990 994 974 3078
	28 969 970 971 990 973 974 3078
	28 969 970 971 990 999 974 3078
	28 969 970 971 990 991 974 3078
	28 969 970 971 981 978 974 3079
	28 969 970 971 981 997 974 3079
	28 969 1011 971 981 994 974 975
	28 969 970 3074 981 994 974 975
	28 969 970 971 3077 994 974 975
	28 969 970 971 981 994 974 3079
	28 969 1011 971 981 999 974 975
	28 969 970 971 3077 999 974 975
	28 969 970 971 3077 991 974 975
	28 969 970 971 977 978 974 3079
	28 969 970 971 977 997 974 3079
	28 969 1011 971 977 994 974 975
	28 969 970 971 972 994 974 975
	28 969 1011 971 977 999 974 975
	28 969 970 971 972 999 974 975
	28 969 970 971 972 991 974 975
	28 969 1011 971 3080 978 974 998
	28 969 970 3074 3080 978 974 998
	28 969 970 971 984 978 974 998
	28 969 970 971 3080 978 974 3075
	28 969 1011 971 3080 994 974 998
	28 969 970 3074 3080 994 974 998
	28 969 970 971 984 994 974 998
	28 969 970 971 3080 994 974 3075
	28 969 1011 971 3080 985 974 998
	28 969 970 971 984 985 974 998
	28 969 970 989 984 985 974 998
	28 969 970 971 984 1003 974 998
	28 969 970 989 984 1003 974 998
	28 969 1011 971 3080 999 974 998
	28 969 1011 989 3080 999 974 998
	28 969 970 3074 3080 999 974 998
	28 969 970 993 3080 999 974 998
	28 969 970 971 984 999 974 998
	28 969 970 989 984 999 974 998
	28 969 970 971 3080 999 974 3075
	28 969 970 989 3080 999 974 3075
	28 969 970 971 984 991 974 998
	28 969 970 989 984 991 974 998
	28 969 970 971 3080 991 974 3075
	28 969 970 989 3080 991 974 3075
	28 969 1011 971 981 978 974 3081
	28 969 970 3074 981 978 974 3081
	28 969 970 971 3077 978 974 3081
	28 969 970 971 981 978 974 1000
	28 969 1011 971 981 994 974 3081
	28 969 970 3074 981 994 974 3081
	28 969 970 971 3077 994 974 3081
	28 969 970 971 981 994 974 1000
	28 969 970 971 981 985 974 1000
	28 969 970 989 981 985 974 1000
	28 969 970 971 981 1003 974 1000
	28 969 970 989 981 1003 974 1000
	28 969 1011 971 981 999 974 3081
	28 969 1011 989 981 999 974 3081
	28 969 970 3074 981 999 974 3081
	28 969 970 993 981 999 974 3081
	28 969 970 971 3077 999 974 3081
	28 969 970 989 3077 999 974 3081
	28 969 970 971 981 999 974 1000
	28 969 970 989 981 999 974 1000
	28 969 970 971 3077 991 974 3081
	28 969 970 989 3077 991 974 3081
	28 969 970 971 981 991 974 1000
	28 969 970 989 981 991 974 1000
	28 969 1011 971 3080 978 974 3076
	28 969 970 3074 3080 978 974 3076
	28 969 970 971 984 978 974 3076
	28 969 970 971 3080 978 974 3078
	28 969 970 971 3080 994 974 3078
	28 969 970 989 3080 994 974 3078
	28 969 970 971 3080 973 974 3078
	28 969 970 989 3080 973 974 3078
	28 969 1011 971 3080 985 974 3076
	28 969 970 971 984 985 974 3076
	28 969 970 989 984 985 974 3076
	28 969 970 971 984 1003 974 3076
	28 969 970 989 984 1003 974 3076
	28 969 1011 971 3080 999 974 3076
	28 969 1011 989 3080 999 974 3076
	28 969 970 3074 3080 999 974 3076
	28 969 970 993 3080 999 974 3076
	28 969 970 971 984 999 974 3076
	28 969 970 989 984 999 974 3076
	28 969 970 971 3080 999 974 3078
	28 969 970 989 3080 999 974 3078
	28 969 970 971 984 991 974 3076
	28 969 970 989 984 991 974 3076
	28 969 970 971 3080 991 974 3078
	28 969 970 989 3080 991 974 3078
	28 969 1011 976 977 978 974 982
	28 969 970 3082 977 978 974 982
	28 969 970 976 972 978 974 982
	28 969 1011 976 977 994 974 982
	28 969 970 976 972 994 974 982
	28 969 970 976 977 994 974 979
	28 969 970 976 972 973 974 982
	28 969 1011 976 977 999 974 982
	28 969 970 3082 977 999 974 982
	28 969 970 976 972 999 974 982
	28 969 970 976 977 999 974 979
	28 969 970 3082 977 991 974 982
	28 969 970 976 972 991 974 982
	28 969 1011 976 990 978 974 982
	28 969 970 976 987 978 974 982
	28 969 970 976 990 978 974 979
	28 969 970 976 987 997 974 982
	28 969 1011 976 990 994 974 982
	28 969 970 3082 990 994 974 982
	28 969 970 976 987 994 974 982
	28 969 970 976 990 994 974 979
	28 969 970 3082 990 999 974 982
	28 969 970 3082 990 991 974 982
	28 969 1011 983 981 978 974 982
	28 969 970 980 981 978 974 982
	28 969 970 983 3077 978 974 982
	28 969 970 983 981 978 974 979
	28 969 970 980 981 994 974 982
	28 969 1011 983 981 999 974 982
	28 969 970 980 981 999 974 982
	28 969 970 983 3077 999 974 982
	28 969 970 983 981 999 974 979
	28 969 970 980 981 991 974 982
	28 969 970 983 3077 991 974 982
	28 969 1011 983 990 978 974 982
	28 969 970 983 987 978 974 982
	28 969 970 983 990 978 974 979
	28 969 970 983 987 997 974 982
	28 969 970 980 990 994 974 982
	28 969 970 980 990 973 974 982
	28 969 970 980 990 999 974 982
	28 969 970 980 990 991 974 982
	28 969 970 995 981 978 974 982
	28 969 970 995 981 997 974 982
	28 969 1011 3083 981 994 974 982
	28 969 970 995 981 994 974 982
	28 969 970 3083 3077 994 974 982
	28 969 970 3083 981 994 974 979
	28 969 1011 3083 981 999 974 982
	28 969 970 3083 3077 999 974 982
	28 969 970 3083 981 999 974 979
	28 969 970 3083 3077 991 974 982
	28 969 970 995 977 978 974 982
	28 969 970 995 977 997 974 982
	28 969 1011 3083 977 994 974 982
	28 969 970 3083 972 994 974 982
	28 969 970 3083 977 994 974 979
	28 969 970 3083 972 973 974 982
	28 969 1011 3083 977 999 974 982
	28 969 970 3083 972 999 974 982
	28 969 970 3083 977 999 974 979
	28 969 970 3083 972 991 974 982
	28 969 1011 976 3080 978 974 982
	28 969 970 3082 3080 978 974 982
	28 969 970 976 984 978 974 982
	28 969 970 976 3080 978 974 979
	28 969 1011 976 3080 994 974 982
	28 969 970 3082 3080 994 974 982
	28 969 970 976 984 994 974 982
	28 969 970 976 3080 994 974 979
	28 969 1011 976 3080 985 974 982
	28 969 970 976 984 985 974 982
	28 969 970 976 3080 985 974 979
	28 969 970 976 984 1003 974 982
	28 969 1011 976 3080 999 974 982
	28 969 970 3082 3080 999 974 982
	28 969 970 976 984 999 974 982
	28 969 970 976 3080 999 974 979
	28 969 970 3082 3080 991 974 982
	28 969 970 976 984 991 974 982
	28 969 1011 1005 981 978 974 982
	28 969 970 3084 981 978 974 982
	28 969 970 1005 3077 978 974 982
	28 969 970 1005 981 978 974 979
	28 969 1011 1005 981 994 974 982
	28 969 970 3084 981 994 974 982
	28 969 970 1005 3077 994 974 982
	28 969 970 1005 981 994 974 979
	28 969 970 3084 981 985 974 982
	28 969 970 3084 981 1003 974 982
	28 969 1011 1005 981 999 974 982
	28 969 970 3084 981 999 974 982
	28 969 970 1005 3077 999 974 982
	28 969 970 1005 981 999 974 979
	28 969 970 3084 981 991 974 982
	28 969 970 1005 3077 991 974 982
	28 969 1011 983 3080 978 974 982
	28 969 970 980 3080 978 974 982
	28 969 970 983 984 978 974 982
	28 969 970 983 3080 978 974 979
	28 969 970 980 3080 994 974 982
	28 969 970 980 3080 973 974 982
	28 969 1011 983 3080 985 974 982
	28 969 970 983 3080 985 974 979
	28 969 970 983 984 1003 974 982
	28 969 1011 983 3080 999 974 982
	28 969 970 980 3080 999 974 982
	28 969 970 983 984 999 974 982
	28 969 970 983 3080 999 974 979
	28 969 970 980 3080 991 974 982
	28 969 970 983 984 991 974 982
	28 969 1004 971 977 978 974 982
	28 969 1004 989 977 978 974 982
	28 969 986 3074 977 978 974 982
	28 969 986 993 977 978 974 982
	28 969 986 971 972 978 974 982
	28 969 986 989 972 978 974 982
	28 969 986 971 977 978 974 979
	28 969 986 989 977 978 974 979
	28 969 986 971 972 994 974 982
	28 969 986 989 972 994 974 982
	28 969 986 971 972 973 974 982
	28 969 986 989 972 973 974 982
	28 969 1004 971 977 999 974 982
	28 969 1004 989 977 999 974 982
	28 969 986 3074 977 999 974 982
	28 969 986 993 977 999 974 982
	28 969 986 971 972 999 974 982
	28 969 986 989 972 999 974 982
	28 969 986 971 977 999 974 979
	28 969 986 989 977 999 974 979
	28 969 1004 971 977 991 974 982
	28 969 1004 989 977 991 974 982
	28 969 986 3074 977 991 974 982
	28 969 986 993 977 991 974 982
	28 969 986 971 972 991 974 982
	28 969 986 989 972 991 974 982
	28 969 986 971 977 991 974 979
	28 969 986 989 977 991 974 979
	28 969 986 989 987 978 974 982
	28 969 986 971 987 997 974 982
	28 969 986 989 987 997 974 982
	28 969 1004 971 990 994 974 982
	28 969 1004 989 990 994 974 982
	28 969 986 3074 990 994 974 982
	28 969 986 993 990 994 974 982
	28 969 986 971 987 994 974 982
	28 969 986 989 987 994 974 982
	28 969 986 971 990 994 974 979
	28 969 986 989 990 994 974 979
	28 969 1004 971 990 999 974 982
	28 969 1004 989 990 999 974 982
	28 969 986 3074 990 999 974 982
	28 969 986 993 990 999 974 982
	28 969 986 971 990 999 974 979
	28 969 986 989 990 999 974 979
	28 969 1004 971 990 991 974 982
	28 969 1004 989 990 991 974 982
	28 969 986 3074 990 991 974 982
	28 969 986 993 990 991 974 982
	28 969 986 971 990 991 974 979
	28 969 986 989 990 991 974 979
	28 969 1001 971 981 978 974 982
	28 969 1001 989 981 978 974 982
	28 969 988 3074 981 978 974 982
	28 969 988 993 981 978 974 982
	28 969 988 971 3077 978 974 982
	28 969 988 989 3077 978 974 982
	28 969 988 971 981 978 974 979
	28 969 988 989 981 978 974 979
	28 969 1001 971 981 994 974 982
	28 969 1001 989 981 994 974 982
	28 969 988 3074 981 994 974 982
	28 969 988 993 981 994 974 982
	28 969 988 971 981 994 974 979
	28 969 988 989 981 994 974 979
	28 969 1001 971 981 973 974 982
	28 969 1001 989 981 973 974 982
	28 969 988 3074 981 973 974 982
	28 969 988 993 981 973 974 982
	28 969 988 971 981 973 974 979
	28 969 988 989 981 973 974 979
	28 969 1001 971 981 999 974 982
	28 969 1001 989 981 999 974 982
	28 969 988 3074 981 999 974 982
	28 969 988 993 981 999 974 982
	28 969 988 971 3077 999 974 982
	28 969 988 989 3077 999 974 982
	28 969 988 971 981 999 974 979
	28 969 988 989 981 999 974 979
	28 969 1001 971 981 991 974 982
	28 969 1001 989 981 991 974 982
	28 969 988 3074 981 991 974 982
	28 969 988 993 981 991 974 982
	28 969 988 971 3077 991 974 982
	28 969 988 989 3077 991 974 982
	28 969 988 971 981 991 974 979
	28 969 988 989 981 991 974 979
	28 969 988 971 987 978 974 982
	28 969 988 989 987 978 974 982
	28 969 988 971 987 997 974 982
	28 969 988 989 987 997 974 982
	28 969 1001 971 990 994 974 982
	28 969 1001 989 990 994 974 982
	28 969 988 3074 990 994 974 982
	28 969 988 993 990 994 974 982
	28 969 988 971 990 994 974 979
	28 969 988 989 990 994 974 979
	28 969 1001 971 990 973 974 982
	28 969 1001 989 990 973 974 982
	28 969 988 3074 990 973 974 982
	28 969 988 993 990 973 974 982
	28 969 988 971 990 973 974 979
	28 969 988 989 990 973 974 979
	28 969 1001 971 990 999 974 982
	28 969 1001 989 990 999 974 982
	28 969 988 3074 990 999 974 982
	28 969 988 993 990 999 974 982
	28 969 988 971 990 999 974 979
	28 969 988 989 990 999 974 979
	28 969 1001 971 990 991 974 982
	28 969 1001 989 990 991 974 982
	28 969 988 3074 990 991 974 982
	28 969 988 993 990 991 974 982
	28 969 988 971 990 991 974 979
	28 969 1002 971 981 978 974 982
	28 969 3085 3074 981 978 974 982
	28 969 3085 971 981 978 974 979
	28 969 1002 971 981 997 974 982
	28 969 3085 3074 981 997 974 982
	28 969 3085 971 981 997 974 979
	28 969 1002 971 981 994 974 982
	28 969 3085 3074 981 994 974 982
	28 969 3085 971 3077 994 974 982
	28 969 3085 971 981 994 974 979
	28 969 3085 971 3077 999 974 982
	28 969 3085 971 3077 991 974 982
	28 969 1002 971 977 978 974 982
	28 969 3085 3074 977 978 974 982
	28 969 3085 971 977 978 974 979
	28 969 1002 971 977 997 974 982
	28 969 3085 3074 977 997 974 982
	28 969 3085 971 977 997 974 979
	28 969 3085 971 972 994 974 982
	28 969 3085 971 972 973 974 982
	28 969 3085 971 972 999 974 982
	28 969 3085 971 972 991 974 982
	28 969 1004 971 3080 978 974 982
	28 969 1004 989 3080 978 974 982
	28 969 986 3074 3080 978 974 982
	28 969 986 993 3080 978 974 982
	28 969 986 971 984 978 974 982
	28 969 986 989 984 978 974 982
	28 969 986 971 3080 978 974 979
	28 969 986 989 3080 978 974 979
	28 969 1004 971 3080 994 974 982
	28 969 1004 989 3080 994 974 982
	28 969 986 3074 3080 994 974 982
	28 969 986 993 3080 994 974 982
	28 969 986 971 984 994 974 982
	28 969 986 989 984 994 974 982
	28 969 986 971 3080 994 974 979
	28 969 986 989 3080 994 974 979
	28 969 986 971 984 985 974 982
	28 969 986 989 984 985 974 982
	28 969 986 971 984 1003 974 982
	28 969 986 989 984 1003 974 982
	28 969 1004 971 3080 999 974 982
	28 969 1004 989 3080 999 974 982
	28 969 986 3074 3080 999 974 982
	28 969 986 993 3080 999 974 982
	28 969 986 971 984 999 974 982
	28 969 986 989 984 999 974 982
	28 969 986 971 3080 999 974 979
	28 969 986 989 3080 999 974 979
	28 969 1004 971 3080 991 974 982
	28 969 1004 989 3080 991 974 982
	28 969 986 3074 3080 991 974 982
	28 969 986 993 3080 991 974 982
	28 969 986 971 984 991 974 982
	28 969 986 989 984 991 974 982
	28 969 986 971 3080 991 974 979
	28 969 986 989 3080 991 974 979
	28 969 3086 971 981 978 974 982
	28 969 3086 989 981 978 974 982
	28 969 992 3074 981 978 974 982
	28 969 992 993 981 978 974 982
	28 969 992 971 3077 978 974 982
	28 969 992 989 3077 978 974 982
	28 969 992 971 981 978 974 979
	28 969 992 989 981 978 974 979
	28 969 3086 971 981 994 974 982
	28 969 3086 989 981 994 974 982
	28 969 992 3074 981 994 974 982
	28 969 992 971 3077 994 974 982
	28 969 992 989 3077 994 974 982
	28 969 992 971 981 994 974 979
	28 969 992 989 981 994 974 979
	28 969 3086 971 981 985 974 982
	28 969 3086 989 981 985 974 982
	28 969 992 3074 981 985 974 982
	28 969 992 993 981 985 974 982
	28 969 992 971 981 985 974 979
	28 969 992 989 981 985 974 979
	28 969 3086 971 981 1003 974 982
	28 969 3086 989 981 1003 974 982
	28 969 992 3074 981 1003 974 982
	28 969 992 993 981 1003 974 982
	28 969 992 971 981 1003 974 979
	28 969 992 989 981 1003 974 979
	28 969 3086 971 981 999 974 982
	28 969 3086 989 981 999 974 982
	28 969 992 3074 981 999 974 982
	28 969 992 993 981 999 974 982
	28 969 992 971 3077 999 974 982
	28 969 992 989 3077 999 974 982
	28 969 992 971 981 999 974 979
	28 969 992 989 981 999 974 979
	28 969 3086 971 981 991 974 982
	28 969 3086 989 981 991 974 982
	28 969 992 3074 981 991 974 982
	28 969 992 993 981 991 974 982
	28 969 992 971 3077 991 974 982
	28 969 992 989 3077 991 974 982
	28 969 992 971 981 991 974 979
	28 969 992 989 981 991 974 979
	28 969 1001 971 3080 978 974 982
	28 969 1001 989 3080 978 974 982
	28 969 988 3074 3080 978 974 982
	28 969 988 993 3080 978 974 982
	28 969 988 971 984 978 974 982
	28 969 988 989 984 978 974 982
	28 969 988 971 3080 978 974 979
	28 969 988 989 3080 978 974 979
	28 969 1001 971 3080 994 974 982
	28 969 1001 989 3080 994 974 982
	28 969 988 3074 3080 994 974 982
	28 969 988 993 3080 994 974 982
	28 969 988 971 3080 994 974 979
	28 969 988 989 3080 994 974 979
	28 969 1001 971 3080 973 974 982
	28 969 1001 989 3080 973 974 982
	28 969 988 3074 3080 973 974 982
	28 969 988 993 3080 973 974 982
	28 969 988 971 3080 973 974 979
	28 969 988 989 3080 973 974 979
	28 969 988 971 984 985 974 982
	28 969 988 989 984 985 974 982
	28 969 988 971 984 1003 974 982
	28 969 988 989 984 1003 974 982
	28 969 1001 971 3080 999 974 982
	28 969 1001 989 3080 999 974 982
	28 969 988 3074 3080 999 974 982
	28 969 988 993 3080 999 974 982
	28 969 988 971 984 999 974 982
	28 969 988 989 984 999 974 982
	28 969 988 971 3080 999 974 979
	28 969 988 989 3080 999 974 979
	28 969 1001 971 3080 991 974 982
	28 969 1001 989 3080 991 974 982
	28 969 988 3074 3080 991 974 982
	28 969 988 993 3080 991 974 982
	28 969 988 971 984 991 974 982
	28 969 988 989 984 991 974 982
	28 969 988 971 3080 991 974 979
	28 969 988 989 3080 991 974 979
	28 969 1011 983 996 978 974 998
	28 969 970 980 996 978 974 998
	28 969 970 983 1006 978 974 998
	28 969 970 983 996 978 974 3075
	28 969 1011 983 996 994 974 998
	28 969 970 980 996 994 974 998
	28 969 970 983 1006 994 974 998
	28 969 970 980 996 973 974 998
	28 969 970 983 1006 973 974 998
	28 969 1011 983 996 999 974 998
	28 969 970 980 996 999 974 998
	28 969 970 983 1006 999 974 998
	28 969 970 983 996 999 974 3075
	28 969 970 980 996 991 974 998
	28 969 970 983 1006 991 974 998
	28 969 970 983 996 991 974 3075
	28 969 1011 3083 996 978 974 998
	28 969 970 995 996 978 974 998
	28 969 970 3083 1006 978 974 998
	28 969 970 3083 1006 997 974 998
	28 969 1011 3083 996 994 974 998
	28 969 970 995 996 994 974 998
	28 969 970 3083 1006 994 974 998
	28 969 970 3083 996 994 974 3075
	28 969 970 3083 996 999 974 3075
	28 969 970 3083 996 991 974 3075
	28 969 1011 976 996 978 974 3076
	28 969 970 3082 996 978 974 3076
	28 969 970 976 1006 978 974 3076
	28 969 970 976 996 978 974 3078
	28 969 970 976 996 994 974 3078
	28 969 970 976 996 973 974 3078
	28 969 1011 976 996 999 974 3076
	28 969 970 3082 996 999 974 3076
	28 969 970 976 1006 999 974 3076
	28 969 970 976 996 999 974 3078
	28 969 970 3082 996 991 974 3076
	28 969 970 976 1006 991 974 3076
	28 969 970 976 996 991 974 3078
	28 969 1011 3083 996 978 974 3076
	28 969 970 995 996 978 974 3076
	28 969 970 3083 1006 978 974 3076
	28 969 970 995 996 997 974 3076
	28 969 970 3083 1006 997 974 3076
	28 969 970 3083 996 994 974 3078
	28 969 970 3083 996 973 974 3078
	28 969 970 3083 996 999 974 3078
	28 969 970 3083 996 991 974 3078
	28 969 970 976 996 978 974 3079
	28 969 970 976 996 997 974 3079
	28 969 1011 976 996 994 974 975
	28 969 970 3082 996 994 974 975
	28 969 970 976 1006 994 974 975
	28 969 970 976 996 994 974 3079
	28 969 1011 976 996 999 974 975
	28 969 970 3082 996 999 974 975
	28 969 970 976 1006 999 974 975
	28 969 970 3082 996 991 974 975
	28 969 970 976 1006 991 974 975
	28 969 970 983 996 978 974 3079
	28 969 970 983 996 997 974 3079
	28 969 1011 983 996 994 974 975
	28 969 970 980 996 994 974 975
	28 969 970 983 1006 994 974 975
	28 969 970 980 996 973 974 975
	28 969 970 983 1006 973 974 975
	28 969 1011 983 996 999 974 975
	28 969 970 983 1006 999 974 975
	28 969 970 980 996 991 974 975
	28 969 970 983 1006 991 974 975
	28 969 1011 1005 996 978 974 998
	28 969 970 3084 996 978 974 998
	28 969 970 1005 1006 978 974 998
	28 969 970 1005 996 978 974 3075
	28 969 1011 1005 996 994 974 998
	28 969 970 3084 996 994 974 998
	28 969 970 1005 1006 994 974 998
	28 969 970 1005 996 994 974 3075
	28 969 1011 1005 996 985 974 998
	28 969 970 3084 996 985 974 998
	28 969 970 1005 1006 985 974 998
	28 969 970 3084 996 1003 974 998
	28 969 970 1005 1006 1003 974 998
	28 969 1011 1005 996 999 974 998
	28 969 970 3084 996 999 974 998
	28 969 970 1005 1006 999 974 998
	28 969 970 1005 996 999 974 3075
	28 969 970 3084 996 991 974 998
	28 969 970 1005 1006 991 974 998
	28 969 970 1005 996 991 974 3075
	28 969 1011 976 996 978 974 3081
	28 969 970 3082 996 978 974 3081
	28 969 970 976 1006 978 974 3081
	28 969 970 976 996 978 974 1000
	28 969 1011 976 996 994 974 3081
	28 969 970 3082 996 994 974 3081
	28 969 970 976 1006 994 974 3081
	28 969 970 976 996 994 974 1000
	28 969 970 976 996 1003 974 1000
	28 969 1011 976 996 999 974 3081
	28 969 970 3082 996 999 974 3081
	28 969 970 976 1006 999 974 3081
	28 969 970 976 996 999 974 1000
	28 969 970 3082 996 991 974 3081
	28 969 970 976 1006 991 974 3081
	28 969 970 976 996 991 974 1000
	28 969 1011 1005 996 978 974 3076
	28 969 970 3084 996 978 974 3076
	28 969 970 1005 1006 978 974 3076
	28 969 970 1005 996 978 974 3078
	28 969 970 1005 996 994 974 3078
	28 969 970 1005 996 973 974 3078
	28 969 1011 1005 996 985 974 3076
	28 969 970 3084 996 985 974 3076
	28 969 970 1005 1006 985 974 3076
	28 969 970 3084 996 1003 974 3076
	28 969 970 1005 1006 1003 974 3076
	28 969 1011 1005 996 999 974 3076
	28 969 970 3084 996 999 974 3076
	28 969 970 1005 1006 999 974 3076
	28 969 970 1005 996 999 974 3078
	28 969 970 3084 996 991 974 3076
	28 969 970 1005 1006 991 974 3076
	28 969 970 1005 996 991 974 3078
	28 969 1004 971 996 978 974 3076
	28 969 1004 989 996 978 974 3076
	28 969 986 3074 996 978 974 3076
	28 969 986 993 996 978 974 3076
	28 969 986 971 1006 978 974 3076
	28 969 986 989 1006 978 974 3076
	28 969 986 971 996 978 974 3078
	28 969 986 989 996 978 974 3078
	28 969 986 971 996 994 974 3078
	28 969 986 989 996 994 974 3078
	28 969 986 971 996 973 974 3078
	28 969 986 989 996 973 974 3078
	28 969 1004 971 996 999 974 3076
	28 969 1004 989 996 999 974 3076
	28 969 986 3074 996 999 974 3076
	28 969 986 993 996 999 974 3076
	28 969 986 971 1006 999 974 3076
	28 969 986 989 1006 999 974 3076
	28 969 986 971 996 999 974 3078
	28 969 986 989 996 999 974 3078
	28 969 1004 971 996 991 974 3076
	28 969 1004 989 996 991 974 3076
	28 969 986 3074 996 991 974 3076
	28 969 986 993 996 991 974 3076
	28 969 986 971 1006 991 974 3076
	28 969 986 989 1006 991 974 3076
	28 969 986 971 996 991 974 3078
	28 969 986 989 996 991 974 3078
	28 969 986 971 996 978 974 3079
	28 969 986 971 996 997 974 3079
	28 969 1004 971 996 994 974 975
	28 969 986 3074 996 994 974 975
	28 969 986 971 1006 994 974 975
	28 969 986 971 996 994 974 3079
	28 969 1004 971 996 999 974 975
	28 969 1004 971 996 991 974 975
	28 969 1001 971 996 978 974 998
	28 969 1001 989 996 978 974 998
	28 969 988 3074 996 978 974 998
	28 969 988 993 996 978 974 998
	28 969 988 971 1006 978 974 998
	28 969 988 989 1006 978 974 998
	28 969 988 971 996 978 974 3075
	28 969 988 989 996 978 974 3075
	28 969 1001 971 996 994 974 998
	28 969 1001 989 996 994 974 998
	28 969 1001 971 996 973 974 998
	28 969 1001 989 996 973 974 998
	28 969 1001 971 996 999 974 998
	28 969 1001 989 996 999 974 998
	28 969 988 3074 996 999 974 998
	28 969 988 993 996 999 974 998
	28 969 988 971 1006 999 974 998
	28 969 988 989 1006 999 974 998
	28 969 988 971 996 999 974 3075
	28 969 988 989 996 999 974 3075
	28 969 1001 971 996 991 974 998
	28 969 1001 989 996 991 974 998
	28 969 988 3074 996 991 974 998
	28 969 988 993 996 991 974 998
	28 969 988 971 1006 991 974 998
	28 969 988 989 1006 991 974 998
	28 969 988 971 996 991 974 3075
	28 969 988 989 996 991 974 3075
	28 969 988 971 996 978 974 3079
	28 969 988 971 996 997 974 3079
	28 969 1001 971 996 994 974 975
	28 969 1001 971 996 999 974 975
	28 969 1001 971 996 991 974 975
	28 969 1002 971 996 997 974 998
	28 969 1002 971 996 994 974 998
	28 969 3085 3074 996 994 974 998
	28 969 3085 971 1006 994 974 998
	28 969 3085 971 996 994 974 3075
	28 969 3085 971 996 999 974 3075
	28 969 3085 971 996 991 974 3075
	28 969 1002 971 996 978 974 3076
	28 969 1002 971 996 997 974 3076
	28 969 3085 971 996 994 974 3078
	28 969 3085 971 996 973 974 3078
	28 969 3085 971 996 999 974 3078
	28 969 3085 971 996 991 974 3078
	28 969 1004 971 996 978 974 3081
	28 969 1004 989 996 978 974 3081
	28 969 986 3074 996 978 974 3081
	28 969 986 993 996 978 974 3081
	28 969 986 971 1006 978 974 3081
	28 969 986 989 1006 978 974 3081
	28 969 986 971 996 978 974 1000
	28 969 986 989 996 978 974 1000
	28 969 1004 971 996 994 974 3081
	28 969 1004 989 996 994 974 3081
	28 969 986 3074 996 994 974 3081
	28 969 986 993 996 994 974 3081
	28 969 986 971 1006 994 974 3081
	28 969 986 989 1006 994 974 3081
	28 969 986 971 996 994 974 1000
	28 969 986 989 996 994 974 1000
	28 969 986 971 996 985 974 1000
	28 969 986 989 996 985 974 1000
	28 969 986 971 996 1003 974 1000
	28 969 1004 971 996 999 974 3081
	28 969 1004 989 996 999 974 3081
	28 969 986 3074 996 999 974 3081
	28 969 986 993 996 999 974 3081
	28 969 986 971 1006 999 974 3081
	28 969 986 989 1006 999 974 3081
	28 969 986 971 996 999 974 1000
	28 969 986 989 996 999 974 1000
	28 969 1004 971 996 991 974 3081
	28 969 1004 989 996 991 974 3081
	28 969 986 3074 996 991 974 3081
	28 969 986 993 996 991 974 3081
	28 969 986 971 1006 991 974 3081
	28 969 986 989 1006 991 974 3081
	28 969 986 971 996 991 974 1000
	28 969 986 989 996 991 974 1000
	28 969 3086 971 996 978 974 998
	28 969 3086 989 996 978 974 998
	28 969 992 3074 996 978 974 998
	28 969 992 993 996 978 974 998
	28 969 992 971 1006 978 974 998
	28 969 992 989 1006 978 974 998
	28 969 992 971 996 978 974 3075
	28 969 992 989 996 978 974 3075
	28 969 3086 971 996 994 974 998
	28 969 3086 989 996 994 974 998
	28 969 992 3074 996 994 974 998
	28 969 992 993 996 994 974 998
	28 969 992 971 1006 994 974 998
	28 969 992 989 1006 994 974 998
	28 969 992 971 996 994 974 3075
	28 969 992 989 996 994 974 3075
	28 969 3086 971 996 985 974 998
	28 969 3086 989 996 985 974 998
	28 969 3086 971 996 1003 974 998
	28 969 3086 989 996 1003 974 998
	28 969 3086 971 996 999 974 998
	28 969 3086 989 996 999 974 998
	28 969 992 3074 996 999 974 998
	28 969 992 993 996 999 974 998
	28 969 992 971 1006 999 974 998
	28 969 992 989 1006 999 974 998
	28 969 992 971 996 999 974 3075
	28 969 992 989 996 999 974 3075
	28 969 3086 971 996 991 974 998
	28 969 3086 989 996 991 974 998
	28 969 992 3074 996 991 974 998
	28 969 992 993 996 991 974 998
	28 969 992 971 1006 991 974 998
	28 969 992 989 1006 991 974 998
	28 969 992 971 996 991 974 3075
	28 969 992 989 996 991 974 3075
	28 969 1001 971 996 978 974 3081
	28 969 1001 989 996 978 974 3081
	28 969 988 3074 996 978 974 3081
	28 969 988 993 996 978 974 3081
	28 969 988 971 1006 978 974 3081
	28 969 988 989 1006 978 974 3081
	28 969 988 971 996 978 974 1000
	28 969 988 989 996 978 974 1000
	28 969 1001 971 996 994 974 3081
	28 969 1001 989 996 994 974 3081
	28 969 1001 971 996 973 974 3081
	28 969 1001 989 996 973 974 3081
	28 969 988 971 996 985 974 1000
	28 969 988 989 996 985 974 1000
	28 969 988 971 996 1003 974 1000
	28 969 988 989 996 1003 974 1000
	28 969 1001 971 996 999 974 3081
	28 969 1001 989 996 999 974 3081
	28 969 988 3074 996 999 974 3081
	28 969 988 993 996 999 974 3081
	28 969 988 971 1006 999 974 3081
	28 969 988 989 1006 999 974 3081
	28 969 988 971 996 999 974 1000
	28 969 988 989 996 999 974 1000
	28 969 1001 971 996 991 974 3081
	28 969 1001 989 996 991 974 3081
	28 969 988 3074 996 991 974 3081
	28 969 988 993 996 991 974 3081
	28 969 988 971 1006 991 974 3081
	28 969 988 989 1006 991 974 3081
	28 969 988 971 996 991 974 1000
	28 969 988 989 996 991 974 1000
	28 969 1004 983 996 978 974 982
	28 969 986 980 996 978 974 982
	28 969 986 983 1006 978 974 982
	28 969 986 983 996 978 974 979
	28 969 986 980 996 994 974 982
	28 969 986 983 1006 994 974 982
	28 969 986 980 996 973 974 982
	28 969 986 983 1006 973 974 982
	28 969 1004 983 996 999 974 982
	28 969 986 980 996 999 974 982
	28 969 986 983 1006 999 974 982
	28 969 986 983 996 999 974 979
	28 969 1004 983 996 991 974 982
	28 969 986 980 996 991 974 982
	28 969 986 983 1006 991 974 982
	28 969 986 983 996 991 974 979
	28 969 986 995 996 978 974 982
	28 969 986 3083 1006 978 974 982
	28 969 986 995 996 997 974 982
	28 969 986 3083 1006 997 974 982
	28 969 1004 3083 996 994 974 982
	28 969 986 995 996 994 974 982
	28 969 986 3083 1006 994 974 982
	28 969 986 3083 996 994 974 979
	28 969 1004 3083 996 999 974 982
	28 969 986 3083 996 999 974 979
	28 969 1004 3083 996 991 974 982
	28 969 986 3083 996 991 974 979
	28 969 1001 976 996 978 974 982
	28 969 988 3082 996 978 974 982
	28 969 988 976 1006 978 974 982
	28 969 988 976 996 978 974 979
	28 969 1001 976 996 994 974 982
	28 969 988 976 996 994 974 979
	28 969 1001 976 996 973 974 982
	28 969 988 976 996 973 974 979
	28 969 1001 976 996 999 974 982
	28 969 988 3082 996 999 974 982
	28 969 988 976 1006 999 974 982
	28 969 988 976 996 999 974 979
	28 969 1001 976 996 991 974 982
	28 969 988 3082 996 991 974 982
	28 969 988 976 1006 991 974 982
	28 969 988 976 996 991 974 979
	28 969 988 995 996 978 974 982
	28 969 988 3083 1006 978 974 982
	28 969 988 995 996 997 974 982
	28 969 988 3083 1006 997 974 982
	28 969 1001 3083 996 994 974 982
	28 969 988 3083 996 994 974 979
	28 969 1001 3083 996 973 974 982
	28 969 988 3083 996 973 974 979
	28 969 1001 3083 996 999 974 982
	28 969 988 3083 996 999 974 979
	28 969 1001 3083 996 991 974 982
	28 969 988 3083 996 991 974 979
	28 969 1002 976 996 978 974 982
	28 969 3085 976 996 978 974 979
	28 969 1002 976 996 997 974 982
	28 969 3085 976 996 997 974 979
	28 969 1002 976 996 994 974 982
	28 969 3085 3082 996 994 974 982
	28 969 3085 976 1006 994 974 982
	28 969 3085 976 996 994 974 979
	28 969 3085 3082 996 999 974 982
	28 969 3085 976 1006 999 974 982
	28 969 3085 3082 996 991 974 982
	28 969 3085 976 1006 991 974 982
	28 969 1002 983 996 978 974 982
	28 969 3085 983 996 978 974 979
	28 969 1002 983 996 997 974 982
	28 969 3085 983 996 997 974 979
	28 969 3085 980 996 994 974 982
	28 969 3085 983 1006 994 974 982
	28 969 3085 980 996 973 974 982
	28 969 3085 983 1006 973 974 982
	28 969 3085 980 996 999 974 982
	28 969 3085 983 1006 999 974 982
	28 969 3085 980 996 991 974 982
	28 969 3085 983 1006 991 974 982
	28 969 986 3084 996 978 974 982
	28 969 986 1005 1006 978 974 982
	28 969 986 1005 996 978 974 979
	28 969 1004 1005 996 994 974 982
	28 969 986 3084 996 994 974 982
	28 969 986 1005 1006 994 974 982
	28 969 986 1005 996 994 974 979
	28 969 986 3084 996 985 974 982
	28 969 986 1005 1006 985 974 982
	28 969 986 3084 996 1003 974 982
	28 969 986 1005 1006 1003 974 982
	28 969 1004 1005 996 999 974 982
	28 969 986 3084 996 999 974 982
	28 969 986 1005 1006 999 974 982
	28 969 986 1005 996 999 974 979
	28 969 1004 1005 996 991 974 982
	28 969 986 3084 996 991 974 982
	28 969 986 1005 1006 991 974 982
	28 969 986 1005 996 991 974 979
	28 969 3086 976 996 978 974 982
	28 969 992 3082 996 978 974 982
	28 969 992 976 1006 978 974 982
	28 969 992 976 996 978 974 979
	28 969 3086 976 996 994 974 982
	28 969 992 3082 996 994 974 982
	28 969 992 976 1006 994 974 982
	28 969 992 976 996 994 974 979
	28 969 3086 976 996 985 974 982
	28 969 992 976 996 985 974 979
	28 969 3086 976 996 1003 974 982
	28 969 992 976 996 1003 974 979
	28 969 3086 976 996 999 974 982
	28 969 992 3082 996 999 974 982
	28 969 992 976 1006 999 974 982
	28 969 992 976 996 999 974 979
	28 969 3086 976 996 991 974 982
	28 969 992 3082 996 991 974 982
	28 969 992 976 996 991 974 979
	28 969 1001 1005 996 978 974 982
	28 969 988 3084 996 978 974 982
	28 969 988 1005 1006 978 974 982
	28 969 988 1005 996 978 974 979
	28 969 1001 1005 996 994 974 982
	28 969 988 1005 996 994 974 979
	28 969 1001 1005 996 973 974 982
	28 969 988 1005 996 973 974 979
	28 969 988 3084 996 985 974 982
	28 969 988 1005 1006 985 974 982
	28 969 988 3084 996 1003 974 982
	28 969 988 1005 1006 1003 974 982
	28 969 1001 1005 996 999 974 982
	28 969 988 3084 996 999 974 982
	28 969 988 1005 1006 999 974 982
	28 969 988 1005 996 999 974 979
	28 969 1001 1005 996 991 974 982
	28 969 988 3084 996 991 974 982
	28 969 988 1005 1006 991 974 982
	28 969 988 1005 996 991 974 979
	28 969 1011 989 977 999 974 3081
	28 969 1007 989 3080 999 974 998
	28 969 1007 989 981 999 974 3076
	28 969 1007 989 981 999 974 3081
	28 969 1008 989 3080 999 974 998
	28 969 1008 989 981 999 974 3076
	28 969 1008 989 981 999 974 3081
	28 969 1009 989 3080 999 974 998
	28 969 1009 989 981 999 974 3076
	28 969 1009 989 981 999 974 3081
	28 969 1010 989 3080 999 974 998
	28 969 1010 989 981 999 974 3076
	28 969 1010 989 981 999 974 3081
	28 969 1011 989 3080 1012 1013 974 998
	28 969 1011 989 981 1012 1013 974 3076
	28 969 1011 989 981 1012 1013 974 3081
	28 969 1014 1015 3080 999 974 998
	28 969 1014 1015 981 999 974 3076
	28 969 1014 1015 981 999 974 3081
	28 969 1011 989 3087 999 974 998
	28 969 1011 989 3088 999 974 3076
	28 969 1011 989 3088 999 974 3081
	28 969 1011 989 3089 999 974 3076
	28 969 1011 989 3089 999 974 3081
	28 969 1011 989 3090 999 974 998
	28 969 1011 989 3091 999 974 3076
	28 969 1011 989 3091 999 974 3081
	28 969 1011 989 3092 999 974 3076
	28 969 1011 989 3092 999 974 3081
	28 969 1011 989 3080 999 974 1020
	28 969 1011 989 981 999 974 3093
	28 969 1011 989 981 999 974 3094
	28 969 1011 989 3080 999 974 1021
	28 969 1011 989 981 999 974 3095
	28 969 1011 989 981 999 974 3096
	28 969 1022 989 3080 999 974 998
	28 969 1022 989 981 999 974 3076
	28 969 1022 989 981 999 974 3081
	28 969 1023 989 3080 999 974 998
	28 969 1023 989 981 999 974 3076
	28 969 1023 989 981 999 974 3081
	28 969 1024 989 3080 999 974 998
	28 969 1024 989 981 999 974 3076
	28 969 1024 989 981 999 974 3081
	28 1025 1011 989 3080 999 974 998
	28 1025 1011 989 981 999 974 3076
	28 1025 1011 989 981 999 974 3081
	28 1026 1011 989 3080 999 974 998
	28 1026 1011 989 981 999 974 3076
	28 1026 1011 989 981 999 974 3081
	28 1027 1011 989 3080 999 974 998
	28 1027 1011 989 981 999 974 3076
	28 1027 1011 989 981 999 974 3081
	"""
}
