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

// MARK: - Cross-module matrix: Landings

extension GraphFuzzerCrossModuleLandings {
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
	@Instantiated#aBuilder#Instantiator<A>
	@Received#leaf#LazilyInstantiated<Leaf>
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Leaf>?
	@Instantiated#mid#Mid
	@Instantiated#bBuilder#Instantiator<B>
	@Instantiated#readerBuilder#Instantiator<Reader>
	@Instantiated#leaf#LazilyInstantiated<A>
	@Instantiated#secondBuilder#Instantiator<Second>
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<A>?
	@Received(onlyIfAvailable: true)#leaf#A?
	@Instantiated#other#A
	@Instantiated#leaf#Instantiator<A>
	@Instantiated#leaf#B
	@Instantiated#bBuilder#SendableInstantiator<B>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true)#renamed#B?
	@Instantiated#leaf#SendableLazilyInstantiated<B>
	@Instantiated#a#LazilyInstantiated<A>
	@Instantiated#otherBuilder#Instantiator<A>
	@Instantiated#reader#Reader
	@Instantiated#midBuilder#Instantiator<Mid>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true)#renamed#Instantiator<Leaf>?
	@Instantiated#b#B
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<A>?
	@Instantiated#aBuilder#SendableInstantiator<A>
	@Instantiated#a#A
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self)#renamed#Instantiator<A>
	@Received#leaf#Instantiator<A>
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<any LeafP>?
	@Instantiated#second#Second
	@Received#leaf#Instantiator<Leaf>
	@Instantiated#leaf#Instantiator<Leaf>
	@Instantiated#b#LazilyInstantiated<B>
	@Received(onlyIfAvailable: true)#leaf#(any AbsentP)?
	@Instantiated#leaf#LazilyInstantiated<Leaf>
	@Received(onlyIfAvailable: true)#leaf#B?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self, onlyIfAvailable: true)#renamed#Instantiator<B>?
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Leaf>?
	@Received(onlyIfAvailable: true)#leaf#Instantiator<Leaf>?
	@Instantiated#leaf#SendableLazilyInstantiated<A>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<(), AnyA>
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#anyBBuilder#ErasedInstantiator<(), AnyB>
	@Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true)#anyCBuilder#ErasedInstantiator<(), AnyC>
	@Received(onlyIfAvailable: true)#leaf#Instantiator<B>?
	@Instantiated#a#SendableLazilyInstantiated<A>
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#leaf#ErasedInstantiator<(), AnyB>
	@Received(onlyIfAvailable: true)#leaf#Leaf?
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<(), AnyA>
	@Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true)#anyBBuilder#SendableErasedInstantiator<(), AnyB>
	@Instantiated#deep#Deep
	@Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true)#anyCBuilder#SendableErasedInstantiator<(), AnyC>
	@Instantiated#engine#Engine
	@Received(onlyIfAvailable: true)#token#Token?
	@Instantiated#leaf#LazilyInstantiated<any LeafP>
	@Instantiated#token#Token
	@Instantiated#cBuilder#SendableInstantiator<C>
	@Received#leaf#LazilyInstantiated<any LeafP>
	@Instantiated#leaf#SendableInstantiator<Leaf>
	@Instantiated#cBuilder#Instantiator<C>
	@Received#twin#SendableInstantiator<Leaf>
	@Instantiated#twin#SendableInstantiator<Leaf>
	@Instantiated#leaf#SendableLazilyInstantiated<Leaf>
	@Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true)#leaf#ErasedInstantiator<(), AnyLeaf>
	@Received#token#Token
	@Instantiated(onlyIfAvailable: true)#twin#(any AbsentP)?
	@Instantiated(onlyIfAvailable: true)#leaf#(any AbsentP)?
	@Received#twin#(any AbsentP)?
	@Instantiated#leaf#Leaf
	@Forwarded#leaf#@Sendable () -> Void#@escaping @Sendable () -> Void
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<@Sendable () -> Void, AnyA>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (@Sendable () -> Void).self, onlyIfAvailable: true)#renamed#(@Sendable () -> Void)?
	@Received#twin#Leaf?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf?.self, onlyIfAvailable: true)#renamed#Leaf?
	@Instantiated(onlyIfAvailable: true)#twin#Leaf?
	@Instantiated(onlyIfAvailable: true)#leaf#Leaf?
	@Instantiated#leaf#LeafP
	@Instantiated#c#C
	@Received(onlyIfAvailable: true)#leaf#LeafP?
	@Received#leaf#SendableLazilyInstantiated<Leaf>
	@Received#leaf#Leaf
	@Received(onlyIfAvailable: true)#leaf#(any LeafP)?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true)#renamed#LeafP?
	@Instantiated#twin#Leaf
	@Received#twin#Leaf
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true)#renamed#Leaf?
	@Instantiated#twin#SendableLazilyInstantiated<Leaf>
	@Instantiated#c#LazilyInstantiated<C>
	@Received#twin#SendableLazilyInstantiated<Leaf>
	@Received#twin#LeafP
	@Received#leaf#LeafP
	@Instantiated#twin#LeafP
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self)#renamed#Leaf
	@Received#twin#LeafAlias
	@Received#leaf#LeafAlias
	@Received(onlyIfAvailable: true)#leaf#LeafAlias?
	@Instantiated#twin#LeafAlias
	@Instantiated#leaf#LeafAlias
	@Received(onlyIfAvailable: true)#a#A?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self)#renamed#Instantiator<Leaf>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: A.self, onlyIfAvailable: true)#renamed#A?
	@Received(onlyIfAvailable: true)#leaf#Instantiator<A>?
	@Instantiated#leaf0#LeafP
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafP.self)#leaf#LeafP
	@Forwarded#leaf#A
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<B>?
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<B>?
	@Instantiated#a#LazilyInstantiated<any AP>
	@Instantiated#b#LazilyInstantiated<any BP>
	@Received(fulfilledByDependencyNamed: "anyBBuilder", ofType: (SendableErasedInstantiator<(), AnyB>).self, onlyIfAvailable: true)#renamed#SendableErasedInstantiator<(), AnyB>?
	@Received(onlyIfAvailable: true)#anyBBuilder#Instantiator<B>?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: LeafAlias.self, onlyIfAvailable: true)#renamed#LeafAlias?
	@Instantiated#panelBuilder#Instantiator<Panel>
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Leaf?>?
	@Instantiated#screenBuilder#Instantiator<Screen>
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Leaf?>?
	@Instantiated#screen#Screen
	@Instantiated#need#any Need
	@Received#leaf#SendableInstantiator<Leaf>
	@Instantiated#leaf#LazilyInstantiated<B>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyA>).self, onlyIfAvailable: true)#renamed#ErasedInstantiator<(), AnyA>?
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#leaf#ErasedInstantiator<(), AnyA>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#twin#ErasedInstantiator<(), AnyA>
	@Received#twin#ErasedInstantiator<(), AnyA>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyA>).self)#renamed#ErasedInstantiator<(), AnyA>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self)#renamed#any LeafP
	@Instantiated#leaf#any LeafP
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: Leaf.self)#leaf#Leaf
	@Instantiated#leaf0#Leaf
	@Received(fulfilledByDependencyNamed: "anyBBuilder", ofType: (ErasedInstantiator<(), AnyB>).self, onlyIfAvailable: true)#renamed#ErasedInstantiator<(), AnyB>?
	@Received(onlyIfAvailable: true)#leaf#(@Sendable () -> Void)?
	@Received#leaf#LazilyInstantiated<B>
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#SendableErasedInstantiator<@Sendable () -> Void, AnyA>
	@Instantiated#leaf#Instantiator<B>
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: B.self)#leaf#B
	@Instantiated#leaf0#LazilyInstantiated<B>
	@Instantiated#cellBuilder#Instantiator<Cell>
	@Instantiated#need0#any Need0
	@Instantiated#holder0#Holder0
	@Instantiated#need1#any Need1
	@Instantiated#holder0Builder#Instantiator<Holder0>
	@Instantiated#need0Lazy#LazilyInstantiated<any Need0>
	@Instantiated#need1Lazy#LazilyInstantiated<any Need1>
	@Instantiated#screenLazy#LazilyInstantiated<Screen>
	@Instantiated#otherPanelBuilder#Instantiator<OtherPanel>
	@Instantiated#otherPanel#OtherPanel
	@Instantiated#otherScreenLazy#LazilyInstantiated<OtherScreen>
	@Instantiated#screenBuilder#SendableInstantiator<Screen>
	@Instantiated#otherScreenBuilder#Instantiator<OtherScreen>
	@Instantiated#otherScreenBuilder#SendableInstantiator<OtherScreen>
	@Instantiated#otherScreenLazy#SendableLazilyInstantiated<OtherScreen>
	@Instantiated#p0#any P0
	@Instantiated#p1#any P1
	@Instantiated#s0OtherBuilder#Instantiator<S0>
	@Instantiated#x0#Instantiator<X0>
	@Instantiated#x1#X1
	@Instantiated#home#Root
	@Instantiated#pTop#any PTop
	@Instantiated#p2#any P2
	@Instantiated#s1Builder#Instantiator<S1>
	@Instantiated#x2#Instantiator<X2>
	@Instantiated#home#Home
	@Instantiated#service#any Service
	@Received#onRefresh#Refresh#@escaping Refresh
	@Instantiated(fulfilledByType: "LocalService", erasedToConcreteExistential: true)#service#AnyService
	@Instantiated#cellLazy#LazilyInstantiated<Cell>
	@Instantiated#outside#Outside
	@Instantiated#cellBuilder#SendableInstantiator<Cell>
	@Instantiated#homeLazy#LazilyInstantiated<Home>
	@Instantiated#cardBuilder#SendableInstantiator<Card>
	@Instantiated#feedBuilder#SendableInstantiator<Feed>
	@Received(onlyIfAvailable: true)#onRefresh#Refresh?
	@Forwarded#onRefresh#Refresh#@escaping Refresh
	@Instantiated#row#Row
	@Instantiated#rowBuilder#Instantiator<Row>
	@Forwarded#onTap#Refresh#@escaping Refresh
	@Instantiated#shelfBuilder#Instantiator<Shelf>
	@Received(fulfilledByDependencyNamed: "onTap", ofType: Refresh.self)#onRefresh#Refresh#@escaping Refresh
	@Instantiated#drawerBuilder#Instantiator<Drawer>
	@Instantiated#drawer#Drawer
	@Instantiated(fulfilledByType: "LocalService")#service#any Service
	@Instantiated#holder#Holder
	@Received#onTap#List.Handler#@escaping List.Handler
	@Received#onTap#Grid.Handler
	@Received#onTap#Handler#@escaping Handler
	@Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true)#anyABuilder#ErasedInstantiator<SendableHandler, AnyA>
	@Instantiated#t3#Instantiator<T3>
	@Instantiated#s1OtherBuilder#SendableInstantiator<S1>
	@Instantiated#x1#Instantiator<X1>
	@Instantiated#s1OtherBuilder#Instantiator<S1>
	@Instantiated#b#Instantiator<B>
	@Instantiated#t2#Instantiator<T2>
	@Instantiated(fulfilledByType: "MidService")#service#any AlphaService
	@Instantiated(onlyIfAvailable: true)#service#(any BetaService)?
	@Instantiated#holder#HolderInner
	@Instantiated#screen#HolderOuter
	@Received#service#ErasedInstantiator<(), any ZetaService>
	@Instantiated(fulfilledByType: "AlphaService")#service#ErasedInstantiator<(), any ZetaService>
	@Instantiated#holder#ZzzInner
	@Received#service#ZetaService
	@Instantiated#service#ZetaService
	@Instantiated(fulfilledByType: "MidService")#service#SendableErasedInstantiator<(), any BetaService>
	@Instantiated#screen#ZzzOuter
	@Instantiated(onlyIfAvailable: true)#service#(any ZetaService)?
	@Instantiated#holder#ScreenInner
	@Instantiated(fulfilledByType: "MidService")#service#any BetaService
	@Instantiated#service#LazilyInstantiated<any BetaService>
	@Instantiated#screen#AardvarkOuter
	@Instantiated#service#any MidService
	@Instantiated#service#LazilyInstantiated<any ZetaService>
	@Instantiated#holder#AardvarkInner
	@Received#service#MidService
	@Instantiated#screen#ScreenOuter
	@Received#service#any AlphaService
	@Received#service#any ZetaService
	@Received(onlyIfAvailable: true)#service#(any MidService)?
	@Received#service#SendableErasedInstantiator<(), any BetaService>
	@Instantiated(fulfilledByType: "ZetaService")#service#SendableErasedInstantiator<(), any BetaService>
	@Instantiated(fulfilledByType: "ZetaService")#service#ErasedInstantiator<(), any MidService>
	@Instantiated#service#MidService
	@Instantiated(onlyIfAvailable: true)#service#(any AlphaService)?
	@Received#service#ErasedInstantiator<(), any MidService>
	@Received#service#LazilyInstantiated<any ZetaService>
	@Received#service#AlphaService
	@Instantiated#service#AlphaService
	@Received#service#any BetaService
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self)#renamed#Instantiator<B>
	@Instantiated#leaf#A
	@Received(fulfilledByDependencyNamed: "leaf", ofType: B.self)#renamed#B
	@Received#leaf#SendableLazilyInstantiated<A>
	@Instantiated(onlyIfAvailable: true)#leaf#B?
	@Instantiated(onlyIfAvailable: true)#leaf#A?
	@Instantiated(onlyIfAvailable: true)#leaf0#Leaf?
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: Leaf?.self)#leaf#Leaf?
	@Instantiated#twin#LazilyInstantiated<Leaf>
	@Received#twin#LazilyInstantiated<Leaf>
	@Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self, onlyIfAvailable: true)#renamed#Instantiator<A>?
	@Instantiated#leaf0#SendableLazilyInstantiated<A>
	@Received(fulfilledByDependencyNamed: "leaf0", ofType: A.self)#leaf#A
	@Received(fulfilledByDependencyNamed: "leaf", ofType: B?.self, onlyIfAvailable: true)#renamed#B?
	@Instantiated#leaf0#LazilyInstantiated<A>
	@Instantiated#leaf0#A
	@Received(fulfilledByDependencyNamed: "bBuilder", ofType: Instantiator<B>.self, onlyIfAvailable: true)#renamed#Instantiator<B>?
	@Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self, onlyIfAvailable: true)#renamed#ErasedInstantiator<(), AnyLeaf>?
	@Instantiated#twin#any LeafP
	@Received#twin#any LeafP
	@Instantiated#screenLazy#SendableLazilyInstantiated<Screen>
	@Instantiated#otherScreen#OtherScreen
	@Instantiated#s1Other#S1
	@Instantiated#s2OtherBuilder#SendableInstantiator<S2>
	@Instantiated#s1Lazy#LazilyInstantiated<S1>
	@Instantiated#x2#X2
	@Instantiated#s2Builder#SendableInstantiator<S2>
	@Instantiated#s2Builder#Instantiator<S2>
	@Instantiated#s1Builder#SendableInstantiator<S1>
	@Instantiated#s2OtherBuilder#Instantiator<S2>
	@Instantiated#p3#any P3
	@Instantiated#s3Lazy#LazilyInstantiated<S3>
	@Instantiated#s1#S1
	@Instantiated#x3#Instantiator<X3>
	@Instantiated#s0Builder#Instantiator<S0>
	@Instantiated#s0OtherLazy#LazilyInstantiated<S0>
	@Instantiated#x0#X0
	@Instantiated#m0#Instantiator<M0>
	@Instantiated#s0Other#S0
	@Instantiated#s2#S2
	@Instantiated#s3Builder#Instantiator<S3>
	@Instantiated#s0Builder#SendableInstantiator<S0>
	@Instantiated#m0#M0
	@Instantiated#m1#M1
	@Instantiated#m2#Instantiator<M2>
	@Instantiated#m2#M2
	@Instantiated#s2Other#S2
	@Instantiated#s2OtherLazy#LazilyInstantiated<S2>
	@Instantiated#s0Lazy#LazilyInstantiated<S0>
	@Instantiated#s3Builder#SendableInstantiator<S3>
	@Received(fulfilledByDependencyNamed: "onTap", ofType: List.Handler.self)#renamed#List.Handler#@escaping List.Handler
	@Received(fulfilledByDependencyNamed: "onTap", ofType: Grid.Handler.self)#renamed#Grid.Handler
	@Received(fulfilledByDependencyNamed: "onTap", ofType: Handler.self)#renamed#Handler#@escaping Handler
	@Instantiated#a#SendableInstantiator<A>
	@Instantiated#c#Instantiator<C>
	@Instantiated#s0OtherBuilder#SendableInstantiator<S0>
	@Instantiated#d#Instantiator<D>
	@Instantiated#a#Instantiator<A>
	@Received#service#LazilyInstantiated<any AlphaService>
	@Instantiated#service#LazilyInstantiated<any AlphaService>
	@Instantiated#service#any AlphaService
	@Received#service#SendableErasedInstantiator<(), any AlphaService>
	@Instantiated(fulfilledByType: "MidService")#service#SendableErasedInstantiator<(), any AlphaService>
	@Instantiated(fulfilledByType: "ZetaService")#service#ErasedInstantiator<(), any AlphaService>
	@Received#service#any MidService
	@Instantiated(fulfilledByType: "AlphaService")#service#any MidService
	@Instantiated#service#any BetaService
	@Received#service#ErasedInstantiator<(), any AlphaService>
	@Instantiated(fulfilledByType: "MidService")#service#ErasedInstantiator<(), any AlphaService>
	@Instantiated(onlyIfAvailable: true)#service#(any MidService)?
	@Instantiated(fulfilledByType: "AlphaService")#service#SendableErasedInstantiator<(), any MidService>
	@Instantiated(fulfilledByType: "AlphaService")#service#ErasedInstantiator<(), any BetaService>
	@Instantiated(fulfilledByType: "ZetaService")#service#any AlphaService
	@Instantiated#service#any ZetaService
	@Received#service#LazilyInstantiated<any BetaService>
	@Instantiated#service#LazilyInstantiated<any MidService>
	@Instantiated(fulfilledByType: "ZetaService")#service#SendableErasedInstantiator<(), any AlphaService>
	@Received(onlyIfAvailable: true)#service#(any AlphaService)?
	@Instantiated(fulfilledByType: "ZetaService")#service#any BetaService
	@Instantiated(fulfilledByType: "MidService")#service#ErasedInstantiator<(), any BetaService>
	@Instantiated(fulfilledByType: "MidService")#service#ErasedInstantiator<(), any ZetaService>
	@Instantiated(fulfilledByType: "AlphaService")#service#any ZetaService
	@Instantiated(fulfilledByType: "ZetaService")#service#ErasedInstantiator<(), any BetaService>
	@Instantiated(fulfilledByType: "AlphaService")#service#SendableErasedInstantiator<(), any ZetaService>
	@Received#service#SendableErasedInstantiator<(), any MidService>
	@Instantiated(fulfilledByType: "ZetaService")#service#SendableErasedInstantiator<(), any MidService>
	@Received#service#ErasedInstantiator<(), any BetaService>
	@Instantiated(fulfilledByType: "AlphaService")#service#any BetaService
	@Instantiated(fulfilledByType: "MidService")#service#any ZetaService
	@Instantiated(fulfilledByType: "AlphaService")#service#SendableErasedInstantiator<(), any BetaService>
	@Received#service#LazilyInstantiated<any MidService>
	@Received(onlyIfAvailable: true)#service#(any BetaService)?
	@Instantiated(fulfilledByType: "MidService")#service#SendableErasedInstantiator<(), any ZetaService>
	@Instantiated(fulfilledByType: "AlphaService")#service#ErasedInstantiator<(), any MidService>
	@Received(onlyIfAvailable: true)#service#(any ZetaService)?
	"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `S~text`, an `@Instantiable` final class in the matrix kit’s own form, as the test matrix wrote it; `R~text`, any other declaration as the test matrix wrote it, its line breaks spelled `^`.
	static let declarationTable = """
	M~App~~
	C~~Leaf~Instantiable~public~0
	S~@Instantiable^public final class A: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(second: Second, a: A) {^        self.a = a^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let a: A^}
	C~~Reader~Instantiable~public~1
	C~~Second~Instantiable~public~2
	C~isRoot: true~Root~Instantiable~public~3
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable~public~4,5
	C~~B~Instantiable~public~0,6,7
	C~~Reader~Instantiable~public~8
	C~~Second~Instantiable~public~9
	C~~Mid~Instantiable~public~0,10,11
	C~~A~Instantiable, @unchecked Sendable~public~12,13
	C~~B~Instantiable, @unchecked Sendable~public~0,7
	C~~Reader~Instantiable, @unchecked Sendable~public~14
	C~~Second~Instantiable, @unchecked Sendable~public~14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3
	C~~Mid~Instantiable, @unchecked Sendable~public~15,16,17,18
	R~public protocol LeafP: AnyObject, Sendable {}
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~LeafP, Instantiable, @unchecked Sendable~public~0
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: (any LeafP)?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Forwarded public let leaf: Leaf^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~Leaf~Instantiable, @unchecked Sendable~public~0
	C~~B~Instantiable, @unchecked Sendable~public~0
	C~~Reader~Instantiable, @unchecked Sendable~public~20
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, leaf: Instantiator<Leaf>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~21,22
	C~~B~Instantiable, @unchecked Sendable~public~23
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~11,19
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,25
	R~public protocol LeafP: AnyObject {}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable~public~4
	S~@Instantiable^public final class B: Instantiable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, a: A) {^        self.a = a^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let a: A^}
	C~~Reader~Instantiable~public~26
	C~~Second~Instantiable~public~27
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>, leaf: Instantiator<A>) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Instantiator<A>^}
	C~~Leaf~Instantiable, @unchecked Sendable~public~
	C~~A~Instantiable, @unchecked Sendable~public~4,28
	C~~Reader~Instantiable, @unchecked Sendable~public~29
	C~~Second~Instantiable, @unchecked Sendable~public~2
	C~~Mid~Instantiable, @unchecked Sendable~public~30,16,18
	R~public protocol AbsentP: AnyObject, Sendable {}
	C~~A~Instantiable, @unchecked Sendable~public~31,18
	C~~Reader~Instantiable, @unchecked Sendable~public~32
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~30,19
	C~~Mid~Instantiable, @unchecked Sendable~public~33,16,17
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: B?) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~34
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~35
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(second: Second, leaf: Instantiator<B>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let leaf: Instantiator<B>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~LeafP, Instantiable, @unchecked Sendable~public~
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, b: LazilyInstantiated<B>) {^        self.b = b^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(reader: Reader, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~27
	C~~Second~Instantiable, @unchecked Sendable~public~36
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, b: B) {^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: B^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~27
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,27
	C~~B~Instantiable, @unchecked Sendable~public~23,37
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~33,3
	C~~Mid~Instantiable, @unchecked Sendable~public~33,16
	C~~A~Instantiable, @unchecked Sendable~public~4,18
	C~~B~Instantiable, @unchecked Sendable~public~0,6
	C~~Reader~Instantiable, @unchecked Sendable~public~9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,13,38
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(renamed: Leaf, leaf: Leaf, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) public let renamed: Leaf^    @Instantiated public let leaf: Leaf^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~32
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(second: Second, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: LazilyInstantiated<Leaf>, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let a: A^}
	C~~Reader~Instantiable~public~2
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf?, leaf0: Leaf?, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf0 = leaf0^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Leaf?.self) public let leaf: Leaf?^    @Instantiated(onlyIfAvailable: true) public let leaf0: Leaf?^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	R~public final class AnyA: Sendable {^    public init(_ value: A) { self.value = value }^    public let value: A^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: A?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~~B~Instantiable, @unchecked Sendable~public~39
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: Instantiator<A>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf: LazilyInstantiated<any LeafP>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<any LeafP>^}
	M~Library~~
	R~public final class AnyB: Sendable {^    public init(_ value: B) { self.value = value }^    public let value: B^}
	R~public final class AnyC: Sendable {^    public init(_ value: C) { self.value = value }^    public let value: C^}
	C~~A~Instantiable, @unchecked Sendable~public~40
	C~~B~Instantiable, @unchecked Sendable~public~41
	C~~C~Instantiable, @unchecked Sendable~public~24,42
	M~App~Library~
	C~~Mid~Instantiable, @unchecked Sendable~public~43,17,44,5
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public init(token: Token?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Token~Instantiable, @unchecked Sendable~public~
	R~public final class AnyLeaf: Sendable {^    public init(_ value: Leaf) { self.value = value }^    public let value: Leaf^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: Leaf) {^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(twin: SendableErasedInstantiator<(), AnyLeaf>, anyABuilder: SendableErasedInstantiator<(), AnyA>, cBuilder: SendableInstantiator<C>, token: Token) {^        self.token = token^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Received public let twin: SendableErasedInstantiator<(), AnyLeaf>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	C~~Second~Instantiable, @unchecked Sendable~public~45
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(second: Second, anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: SendableErasedInstantiator<(), AnyLeaf>, twin: SendableErasedInstantiator<(), AnyLeaf>, token: Token) {^        self.token = token^        self.twin = twin^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: SendableErasedInstantiator<(), AnyLeaf>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let twin: SendableErasedInstantiator<(), AnyLeaf>^    @Instantiated public let token: Token^}
	R~public final class AnyA {^    public init(_ value: A) { self.value = value }^    public let value: A^}
	R~public final class AnyB {^    public init(_ value: B) { self.value = value }^    public let value: B^}
	R~public final class AnyC {^    public init(_ value: C) { self.value = value }^    public let value: C^}
	S~@Instantiable^public final class A: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(secondBuilder: Instantiator<Second>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.anyCBuilder = anyCBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~~C~Instantiable~public~46
	C~~Reader~Instantiable~public~37
	C~~Second~Instantiable~public~29
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), token: Token, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.token = token^    }^^    @Received public let token: Token^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Token: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	R~public final class Stamp: Sendable {^    public init() {}^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: LazilyInstantiated<B>, leaf: Leaf) {^        self.stamp = stamp^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, c: LazilyInstantiated<C>, token: Token) {^        self.stamp = stamp^        self.token = token^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let c: LazilyInstantiated<C>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: SendableInstantiator<A>, leaf: SendableLazilyInstantiated<Leaf>) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Instantiator<Leaf>?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>, token: Token) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	R~public final class Engine: Sendable {^    public init() {}^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47,5,48
	C~~B~Instantiable, @unchecked Sendable~public~49
	C~~C~Instantiable, @unchecked Sendable~public~38,23
	C~~Reader~Instantiable, @unchecked Sendable~public~22
	C~~Deep~Instantiable, @unchecked Sendable~public~50
	C~~Root~Instantiable, @unchecked Sendable~public~3
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~LeafP, Instantiable, @unchecked Sendable~public~51
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~13,52,5,48
	C~~B~Instantiable, @unchecked Sendable~public~53,54,39
	C~~C~Instantiable, @unchecked Sendable~public~39
	C~~Reader~Instantiable, @unchecked Sendable~public~55
	C~~Root~Instantiable, @unchecked Sendable~public~53,19
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,33
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~4,56,50
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~57,56,58,50
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~16
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~2
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~0,4,5,59
	C~~Leaf~Instantiable, @unchecked Sendable~public~51
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~60,47,18
	C~~B~Instantiable, @unchecked Sendable~public~53,49,39,50
	C~~Reader~Instantiable, @unchecked Sendable~public~36
	C~~Mid~Instantiable, @unchecked Sendable~public~61,0,10
	C~~Leaf~Instantiable, @unchecked Sendable~public~62
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47,18,63
	C~~B~Instantiable, @unchecked Sendable~public~53,49,64,65
	C~~C~Instantiable, @unchecked Sendable~public~24,66
	C~~Reader~Instantiable, @unchecked Sendable~public~45
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~53,24
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47,67,18,48
	C~~B~Instantiable, @unchecked Sendable~public~49,68
	C~~C~Instantiable, @unchecked Sendable~public~68
	C~~Reader~Instantiable, @unchecked Sendable~public~69
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~68,40
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~40,28
	C~~B~Instantiable, @unchecked Sendable~public~53,41,70,50
	C~~C~Instantiable, @unchecked Sendable~public~46
	C~~Reader~Instantiable, @unchecked Sendable~public~2
	C~~Second~Instantiable, @unchecked Sendable~public~71
	C~~Root~Instantiable, @unchecked Sendable~public~53,72,73,19
	C~~Mid~Instantiable, @unchecked Sendable~public~60,23,10,18
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~21,74,28,50
	C~~B~Instantiable, @unchecked Sendable~public~75,39,50
	C~~Second~Instantiable, @unchecked Sendable~public~76
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~0,18
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~21,60,5,50
	C~~B~Instantiable, @unchecked Sendable~public~53,75,0,28,50
	C~~C~Instantiable, @unchecked Sendable~public~0,33
	C~~Reader~Instantiable, @unchecked Sendable~public~77
	C~~Second~Instantiable, @unchecked Sendable~public~77
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13
	R~public typealias LeafAlias = any LeafP
	C~fulfillingAdditionalTypes: [LeafP.self, LeafAlias.self]~Leaf~LeafP, Instantiable, @unchecked Sendable~public~
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(deep: Deep, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: LeafAlias) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: LeafAlias^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~78
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public init(reader: Reader, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47,73,50
	C~~B~Instantiable, @unchecked Sendable~public~49,60,70
	C~~C~Instantiable, @unchecked Sendable~public~23
	C~~Reader~Instantiable, @unchecked Sendable~public~1
	C~~Second~Instantiable, @unchecked Sendable~public~37
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~3,72
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,5,28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~13,18,50
	C~~B~Instantiable, @unchecked Sendable~public~54,24,50
	C~~C~Instantiable, @unchecked Sendable~public~24
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19
	C~~Mid~Instantiable, @unchecked Sendable~public~46,40,28
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, a: LazilyInstantiated<A>, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<Leaf>, a: LazilyInstantiated<A>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self) public let renamed: Instantiator<Leaf>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, a: SendableLazilyInstantiated<A>) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47,52,5,50
	C~generateMock: .public~B~Instantiable, @unchecked Sendable~public~39,50
	C~generateMock: .public~Reader~Instantiable, @unchecked Sendable~public~79
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~19
	C~generateMock: .public~Mid~Instantiable, @unchecked Sendable~public~16,52
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~74,47,28,48
	C~~B~Instantiable, @unchecked Sendable~public~66,49
	C~~C~Instantiable, @unchecked Sendable~public~16
	C~~Reader~Instantiable, @unchecked Sendable~public~79
	C~~Second~Instantiable, @unchecked Sendable~public~80
	C~~Root~Instantiable, @unchecked Sendable~public~43,5
	R~public final class Leaf: @unchecked Sendable {^    public init() {}^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~13,18,81
	C~~B~Instantiable, @unchecked Sendable~public~54,82
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~3,66
	C~~Mid~Instantiable, @unchecked Sendable~public~46,40,66
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47,52,50
	C~~B~Instantiable, @unchecked Sendable~public~53,49,50
	C~~Second~Instantiable, @unchecked Sendable~public~83
	C~~Root~Instantiable, @unchecked Sendable~public~53,3
	C~~Mid~Instantiable, @unchecked Sendable~public~24,60,5,28
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~84,31,5
	C~~B~Instantiable, @unchecked Sendable~public~53,85,0,86,50
	C~~C~Instantiable, @unchecked Sendable~public~0
	C~~Root~Instantiable, @unchecked Sendable~public~53,60,3
	C~~Mid~Instantiable, @unchecked Sendable~public~46,27
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~31,66,50
	C~~B~Instantiable, @unchecked Sendable~public~85,66,87,50
	C~~C~Instantiable, @unchecked Sendable~public~23,45
	C~~Reader~Instantiable, @unchecked Sendable~public~88
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~19,89
	C~~Mid~Instantiable, @unchecked Sendable~public~46,17,74,5
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~60,40,18
	C~~B~Instantiable, @unchecked Sendable~public~41,28,50
	C~~Root~Instantiable, @unchecked Sendable~public~30,16,31
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~40,18,50
	C~~B~Instantiable, @unchecked Sendable~public~53,66,41,23
	C~~C~Instantiable, @unchecked Sendable~public~66,23,90
	C~~Reader~Instantiable, @unchecked Sendable~public~83
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~53,24,17
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: B?, anyBBuilder: SendableErasedInstantiator<(), AnyB>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.deep = deep^    }^^    @Forwarded public let leaf: B?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: SendableErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: B?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: B?^}
	S~@Instantiable^public final class Deep: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<B?, AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<B?, AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: SendableInstantiator<B>, leaf: LeafP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leaf: LeafP^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(cBuilder: SendableInstantiator<C>, leaf: LazilyInstantiated<any LeafP>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let leaf: LazilyInstantiated<any LeafP>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Leaf>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^    }^^    @Received public let token: Token^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: LazilyInstantiated<B>, leaf: Leaf, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: Leaf^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: Leaf, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: Leaf^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: (any AbsentP)?, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, reader: Reader, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^        self.deep = deep^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableErasedInstantiator<(), AnyLeaf>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableErasedInstantiator<(), AnyLeaf>?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Leaf, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: Leaf^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let second: Second^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	R~public final class Engine {^    public init() {}^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<any LeafP>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<any LeafP>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, leaf: LazilyInstantiated<any LeafP>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let leaf: LazilyInstantiated<any LeafP>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<any LeafP>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: LazilyInstantiated<any LeafP>^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: LeafP, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let leaf: LeafP^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, leaf: SendableLazilyInstantiated<Leaf>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: Leaf?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<any LeafP>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.second = second^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: SendableLazilyInstantiated<B>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: SendableLazilyInstantiated<C>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable(generateMock: .public)^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: ((any AbsentP)?).self) public let renamed: (any AbsentP)?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: LazilyInstantiated<A>, leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	R~public protocol AbsentP: AnyObject {}
	C~generateMock: .public~A~Instantiable~public~40,18,50
	C~generateMock: .public~B~Instantiable~public~0
	C~generateMock: .public~Reader~Instantiable~public~32
	C~generateMock: .public~Root~Instantiable~public~3,64
	C~generateMock: .public~Mid~Instantiable~public~24,21,64
	C~fulfillingAdditionalTypes: [LeafP.self, LeafAlias.self]~Leaf~LeafP, Instantiable~public~
	C~generateMock: .public~A~Instantiable~public~4,28,50
	C~generateMock: .public~B~Instantiable~public~0,5,91
	C~generateMock: .public~Reader~Instantiable~public~92
	C~generateMock: .public~Second~Instantiable~public~93
	C~generateMock: .public~Root~Instantiable~public~3,94
	C~generateMock: .public~Mid~Instantiable~public~0,4,95
	C~generateMock: .public~A~Instantiable~public~31,18,50
	C~generateMock: .public~B~Instantiable~public~95,85
	C~generateMock: .public~C~Instantiable~public~46
	C~generateMock: .public~Reader~Instantiable~public~93
	C~generateMock: .public~Root~Instantiable~public~16,31
	C~generateMock: .public~A~Instantiable~public~40,5
	C~generateMock: .public~B~Instantiable~public~24,50
	C~generateMock: .public~Reader~Instantiable~public~96
	C~generateMock: .public~Root~Instantiable~public~19
	C~generateMock: .public~Mid~Instantiable~public~46,40
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~34
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>, leaf: B) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: B^}
	C~~A~Instantiable, @unchecked Sendable~public~4,5,45
	C~~B~Instantiable, @unchecked Sendable~public~73,0
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,10
	C~~A~Instantiable, @unchecked Sendable~public~13,28
	C~~B~Instantiable, @unchecked Sendable~public~66,24
	C~~Reader~Instantiable, @unchecked Sendable~public~97
	C~~Mid~Instantiable, @unchecked Sendable~public~30,23,10,5
	C~~A~Instantiable~public~33,4
	C~~B~Instantiable~public~24,7
	C~~Reader~Instantiable~public~45
	C~~Second~Instantiable~public~45
	C~isRoot: true~Root~Instantiable~public~30,0,4,18
	C~~A~Instantiable, @unchecked Sendable~public~21,45
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,30
	C~~Mid~Instantiable, @unchecked Sendable~public~16,20
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: B?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable~public~0
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: LeafP, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: LeafP?, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: A?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(reader: Reader, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf0: SendableLazilyInstantiated<A>, mid: Mid) {^        self.mid = mid^        self.leaf0 = leaf0^    }^^    @Instantiated public let leaf0: SendableLazilyInstantiated<A>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: A.self) public let leaf: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~31
	C~~B~Instantiable, @unchecked Sendable~public~0,45
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,37
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, leaf: Leaf?, b: B) {^        self.b = b^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,5
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,2
	C~~A~Instantiable, @unchecked Sendable~public~13,45
	C~~B~Instantiable, @unchecked Sendable~public~24,66,18
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,60
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>?, readerBuilder: Instantiator<Reader>, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: A, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let leaf: A^    @Instantiated public let a: A^}
	C~~Reader~Instantiable, @unchecked Sendable~public~98
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: A, leaf0: SendableLazilyInstantiated<A>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf0 = leaf0^        self.leaf = leaf^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: A.self) public let leaf: A^    @Instantiated public let leaf0: SendableLazilyInstantiated<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: A?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~99
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: A?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~31,36
	C~~Second~Instantiable, @unchecked Sendable~public~78
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73,19
	C~~Mid~Instantiable, @unchecked Sendable~public~66,23,13
	C~~A~Instantiable, @unchecked Sendable~public~31,5
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~23,7
	C~~Second~Instantiable, @unchecked Sendable~public~79
	C~~Mid~Instantiable, @unchecked Sendable~public~24,100,101
	C~~A~Instantiable~public~4,8,28
	C~~B~Instantiable~public~0
	C~~Second~Instantiable~public~98
	C~isRoot: true~Root~Instantiable~public~19
	C~~Mid~Instantiable~public~24,21,102
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(second: Second, b: B) {^        self.b = b^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: A?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: A, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: A^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable~public~31
	C~~B~Instantiable~public~0,5,28
	C~~Reader~Instantiable~public~14
	C~~Second~Instantiable~public~103
	C~isRoot: true~Root~Instantiable~public~19,12
	C~~Mid~Instantiable~public~24,21,12
	C~~B~Instantiable, @unchecked Sendable~public~24,27
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,60
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10,33
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (any AbsentP)?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<A>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<A>?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self, onlyIfAvailable: true) public let renamed: Instantiator<A>?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~104
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	R~public protocol AP: AnyObject, Sendable {}
	R~public protocol BP: AnyObject, Sendable {}
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~105,106,73
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~47
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~49,23,18
	C~~Reader~Instantiable, @unchecked Sendable~public~37
	C~~A~Instantiable, @unchecked Sendable~public~47
	C~~B~Instantiable, @unchecked Sendable~public~49,7
	C~~C~Instantiable, @unchecked Sendable~public~23,107
	C~~Second~Instantiable, @unchecked Sendable~public~108
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10
	C~generateDependencyTree: true~Mid~Instantiable, @unchecked Sendable~public~30,105,106
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable, @unchecked Sendable~public~13
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~54,5
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~61,3
	C~~A~Instantiable, @unchecked Sendable~public~21,75
	C~fulfillingAdditionalTypes: [LeafAlias.self]~B~LeafP, Instantiable, @unchecked Sendable~public~39,103
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,95
	C~~Mid~Instantiable, @unchecked Sendable~public~43,109
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.second = second^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let second: Second^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Leaf>, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(a: A, renamed: Leaf?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Instantiated public let a: A^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let renamed: Leaf?^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyBBuilder: ErasedInstantiator<(), AnyB>, twin: ErasedInstantiator<(), AnyLeaf>) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let twin: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), twin: ErasedInstantiator<(), AnyLeaf>, leaf: LazilyInstantiated<any LeafP>?, anyABuilder: SendableErasedInstantiator<(), AnyA>, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Received public let twin: ErasedInstantiator<(), AnyLeaf>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), mid: Mid, leaf: ErasedInstantiator<(), AnyLeaf>) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: ErasedInstantiator<(), AnyLeaf>?, otherBuilder: Instantiator<A>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: ErasedInstantiator<(), AnyLeaf>?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), second: Second, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: SendableInstantiator<A>, leaf: Leaf) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: SendableInstantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: Instantiator<Leaf>) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self) public let renamed: Instantiator<Leaf>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Leaf?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, otherBuilder: Instantiator<A>, a: A, leaf: Instantiator<Leaf>) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^    @Instantiated public let leaf: Instantiator<Leaf>^}
	M~Base~~
	R~public protocol Need: Sendable {}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    public init(need: any Need, leaf: LazilyInstantiated<Leaf?>) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: LazilyInstantiated<Leaf?>^}
	M~Feature~Base~
	C~generateDependencyTree: true, generateMock: .public~Screen~Instantiable, @unchecked Sendable~~110
	M~App~Base Feature~Feature
	C~~Row~Instantiable, @unchecked Sendable~public~45
	C~~Cell~Instantiable, @unchecked Sendable~public~111
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(cell: Cell, row: Row) {^        self.row = row^        self.cell = cell^    }^^    @Instantiated public let cell: Cell^    @Instantiated public let row: Row^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~112
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    public init(need: any Need, leaf: SendableLazilyInstantiated<Leaf?>) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: SendableLazilyInstantiated<Leaf?>^}
	C~generateMock: .public~Screen~Instantiable, @unchecked Sendable~~110
	C~~Cell~Instantiable, @unchecked Sendable~public~113
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, cell: Cell, leaf: Leaf?) {^        self.leaf = leaf^        self.cell = cell^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~112
	M~Feature~~
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need: any Need, leaf: LazilyInstantiated<Leaf?>) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: LazilyInstantiated<Leaf?>^}
	C~generateDependencyTree: true~Screen~Instantiable, @unchecked Sendable~~110
	M~App~Feature~
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~112
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need: any Need, leaf: SendableLazilyInstantiated<Leaf?>) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: SendableLazilyInstantiated<Leaf?>^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, cell: Cell, leaf: SendableLazilyInstantiated<Leaf?>?) {^        self.leaf = leaf^        self.cell = cell^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf?>?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~114
	C~generateDependencyTree: true~Screen~Instantiable, @unchecked Sendable~~115
	C~~Cell~Instantiable, @unchecked Sendable~public~2
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(cell: Cell, leaf: Instantiator<Leaf>?) {^        self.leaf = leaf^        self.cell = cell^    }^^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screen: Screen, leaf: LazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need: any Need, leaf: Leaf) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: Leaf^}
	C~~Cell~Instantiable, @unchecked Sendable~public~45
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, cell: Cell, leaf: LazilyInstantiated<Leaf>?) {^        self.leaf = leaf^        self.cell = cell^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need: any Need, leaf: SendableInstantiator<Leaf>) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Instantiated public let leaf: SendableInstantiator<Leaf>^}
	C~~Cell~Instantiable, @unchecked Sendable~public~116
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, cell: Cell, leaf: LazilyInstantiated<Leaf?>?) {^        self.leaf = leaf^        self.cell = cell^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf?>?^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(cell: Cell, leaf: SendableLazilyInstantiated<Leaf>?) {^        self.leaf = leaf^        self.cell = cell^    }^^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, leaf: Leaf) {^        self.leaf = leaf^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let leaf: Leaf^}
	C~~Cell~Instantiable, @unchecked Sendable~public~36
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, cell: Cell, leaf: SendableInstantiator<Leaf>?) {^        self.leaf = leaf^        self.cell = cell^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: SendableInstantiator<Leaf>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, leaf: SendableLazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need: any Need, leaf: Leaf?) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: Leaf?^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(cell: Cell, leaf: LazilyInstantiated<Leaf?>?) {^        self.leaf = leaf^        self.cell = cell^    }^^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf?>?^}
	C~~Cell~Instantiable, @unchecked Sendable~public~37
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(cell: Cell, leaf: Leaf?) {^        self.leaf = leaf^        self.cell = cell^    }^^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screen: Screen, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), token: Token?) {^        self.stamp = stamp^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), second: Second, leaf: SendableLazilyInstantiated<Leaf>, a: LazilyInstantiated<any AP>) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let a: LazilyInstantiated<any AP>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: SendableLazilyInstantiated<Leaf>) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Instantiator<Leaf>?, b: SendableLazilyInstantiated<B>) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), c: SendableLazilyInstantiated<C>, token: Token) {^        self.stamp = stamp^        self.token = token^        self.c = c^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LeafP, mid: Mid, token: Token) {^        self.stamp = stamp^        self.token = token^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let mid: Mid^    @Instantiated public let token: Token^}
	C~generateMock: .public~A~Instantiable~public~40,41,95,50
	C~fulfillingAdditionalTypes: [LeafAlias.self]~B~LeafP, Instantiable~public~0
	C~~C~Instantiable~public~0,117
	C~~Reader~Instantiable~public~42
	C~~Root~Instantiable~public~3
	C~~Mid~Instantiable~public~24,5
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self], generateMock: .public)^public final class A: LeafP, Instantiable {^    public init(cBuilder: Instantiator<C>, bBuilder: Instantiator<B>, leaf: (any AbsentP)?) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(secondBuilder: Instantiator<Second>, a: A, leaf: A) {^        self.leaf = leaf^        self.a = a^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let a: A^    @Instantiated public let leaf: A^}
	C~~C~Instantiable~public~24
	C~~Reader~Instantiable~public~27
	S~@Instantiable^public final class Mid: Instantiable {^    public init(reader: Reader, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, leaf: LazilyInstantiated<Leaf>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, a: SendableLazilyInstantiated<A>) {^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(reader: Reader, anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: ErasedInstantiator<(), AnyA>, twin: ErasedInstantiator<(), AnyA>) {^        self.twin = twin^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let twin: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, twin: ErasedInstantiator<(), AnyA>, anyABuilder: ErasedInstantiator<(), AnyA>, anyCBuilder: ErasedInstantiator<(), AnyC>, leaf: A) {^        self.leaf = leaf^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Received public let twin: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let leaf: A^}
	C~~Reader~Instantiable~public~118
	S~@Instantiable^public final class Root: Instantiable {^    public init(otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(deep: Deep, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(renamed: ErasedInstantiator<(), AnyLeaf>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self, onlyIfAvailable: true) public let renamed: ErasedInstantiator<(), AnyLeaf>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: ErasedInstantiator<(), AnyLeaf>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, otherBuilder: Instantiator<A>, a: SendableLazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: SendableLazilyInstantiated<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~40,119,120,48
	C~~B~Instantiable, @unchecked Sendable~public~0,119,5,121
	C~~Reader~Instantiable, @unchecked Sendable~public~122
	C~~Mid~Instantiable, @unchecked Sendable~public~39,119
	C~generateMock: .public~A~Instantiable~public~4,57
	C~~B~Instantiable~public~24,50
	C~~Root~Instantiable~public~19
	C~~Mid~Instantiable~public~16,5
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~LeafP, Instantiable~public~
	C~generateMock: .public~A~Instantiable~public~40,41,123,48
	C~~B~Instantiable~public~124,24
	C~~Deep~Instantiable~public~50
	C~generateMock: true~Root~Instantiable~public~124,46,40
	C~~Leaf~Instantiable~public~
	C~generateMock: .public~A~Instantiable~public~4,57,125,50
	C~~B~Instantiable~public~46
	C~~Reader~Instantiable~public~78
	C~~Root~Instantiable~public~16,17,126,18
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(c: C, b: B) {^        self.b = b^        self.c = c^    }^^    @Instantiated public let c: C^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, leaf: Instantiator<Leaf>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable {^    public init(leaf: Instantiator<Leaf>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~Second~Instantiable~public~32
	C~generateMock: true~Root~Instantiable~public~19
	S~@Instantiable^public final class Mid: Instantiable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~generateMock: .public~A~Instantiable~public~40,41,127,48
	C~~B~Instantiable~public~24
	C~~Reader~Instantiable~public~108
	C~~Mid~Instantiable~public~0,10,5
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(engine: Engine, twin: Leaf, second: Second, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.second = second^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let twin: Leaf^    @Instantiated public let second: Second^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(twin: Leaf, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.twin = twin^    }^^    @Received public let twin: Leaf^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	C~~Second~Instantiable~public~1
	S~@Instantiable^public final class Root: Instantiable {^    public init(leaf: Leaf, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: LazilyInstantiated<Leaf>?, anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, second: Second, aBuilder: Instantiator<A>, leaf: Instantiator<A>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let second: Second^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Instantiator<A>^}
	C~~C~Instantiable~public~0
	C~~Reader~Instantiable~public~32
	C~~Second~Instantiable~public~26
	S~@Instantiable^public final class Mid: Instantiable {^    public init(reader: Reader, aBuilder: Instantiator<A>, leaf: (any AbsentP)?) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	C~~A~Instantiable, @unchecked Sendable~public~67,31,50
	C~~B~Instantiable, @unchecked Sendable~public~85,0,50
	C~~Reader~Instantiable, @unchecked Sendable~public~128
	C~~Second~Instantiable, @unchecked Sendable~public~129
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~3
	C~~Mid~Instantiable, @unchecked Sendable~public~130,5,28
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, c: C, b: B, leaf: Leaf) {^        self.leaf = leaf^        self.b = b^        self.c = c^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let c: C^    @Instantiated public let b: B^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class B: Instantiable {^    public init(twin: Leaf, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.twin = twin^    }^^    @Received public let twin: Leaf^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable {^    public init(aBuilder: Instantiator<A>, leaf: Leaf) {^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class Root: Instantiable {^    public init(other: A, aBuilder: Instantiator<A>, twin: Leaf) {^        self.twin = twin^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let twin: Leaf^}
	C~generateMock: .public~A~Instantiable~public~4,57,42,28,50
	C~fulfillingAdditionalTypes: [LeafAlias.self]~B~LeafP, Instantiable~public~46,131,50
	C~~Second~Instantiable~public~42
	C~~Mid~Instantiable~public~24,21,95
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, a: A) {^        self.stamp = stamp^        self.a = a^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let a: A^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: B?, a: A) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: B) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: B^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: B, midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), second: Second, otherBuilder: Instantiator<A>, a: A) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Leaf: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, reader: Reader, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let reader: Reader^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: A, twin: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.twin = twin^    }^^    @Instantiated public let a: A^    @Received public let twin: (any AbsentP)?^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: (any AbsentP)?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(twin: (any AbsentP)?, leaf: (any AbsentP)?, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated(onlyIfAvailable: true) public let twin: (any AbsentP)?^    @Instantiated(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, leaf: Leaf?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let bBuilder: Instantiator<B>^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class Leaf: Instantiable {^    public let stamp: Stamp^    public init(token: Token, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^    }^^    @Received public let token: Token^}
	S~@Instantiable^public final class Token: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp()) {^        self.stamp = stamp^    }^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, leaf: LazilyInstantiated<Leaf>, readerBuilder: Instantiator<Reader>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(token: Token, aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: LazilyInstantiated<Leaf>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(leaf: Leaf?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class Deep: Instantiable {^    public let stamp: Stamp^    public init(engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(token: Token, a: A, b: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.a = a^        self.b = b^    }^^    @Instantiated public let token: Token^    @Instantiated public let a: A^    @Instantiated public let b: B^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafAlias.self], generateMock: .public)^public final class A: LeafP, Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), deep: Deep, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, leaf: A, a: A) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: A^    @Instantiated public let a: A^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: A) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: A^}
	S~@Instantiable(generateMock: .public)^public final class Deep: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LeafAlias, b: B, a: A) {^        self.stamp = stamp^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafAlias^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), token: Token?, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.token = token^    }^^    @Received(onlyIfAvailable: true) public let token: Token?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), deep: Deep, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, anyABuilder: ErasedInstantiator<(), AnyA>, token: Token) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: SendableLazilyInstantiated<Leaf>?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^}
	S~@Instantiable^public final class Deep: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>, token: Token) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: any LeafP, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: any LeafP^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Leaf: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	R~public final class AnyLeaf {^    public init(_ value: Leaf) { self.value = value }^    public let value: Leaf^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), deep: Deep, twin: ErasedInstantiator<(), AnyLeaf>, leaf: ErasedInstantiator<(), AnyLeaf>, bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.twin = twin^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let twin: ErasedInstantiator<(), AnyLeaf>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), twin: ErasedInstantiator<(), AnyLeaf>, renamed: ErasedInstantiator<(), AnyLeaf>, readerBuilder: Instantiator<Reader>, anyABuilder: ErasedInstantiator<(), AnyA>, cBuilder: Instantiator<C>) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.renamed = renamed^        self.twin = twin^    }^^    @Received public let twin: ErasedInstantiator<(), AnyLeaf>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self) public let renamed: ErasedInstantiator<(), AnyLeaf>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: ErasedInstantiator<(), AnyLeaf>) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self) public let renamed: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable^public final class Deep: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine) {^        self.stamp = stamp^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: ErasedInstantiator<(), AnyLeaf>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self, LeafAlias.self])^public final class Leaf: LeafP, Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LeafAlias, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafAlias^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, second: Second, leaf: LeafAlias?, a: A) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: LeafAlias?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), a: A) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LeafAlias?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafAlias?^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), otherBuilder: Instantiator<A>, a: A) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, c: C, leaf: Leaf?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^    }^^    @Instantiated public let b: B^    @Instantiated public let c: C^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Leaf>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: SendableLazilyInstantiated<Leaf>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: LazilyInstantiated<Leaf>, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, b: B) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: ErasedInstantiator<(), AnyA>, c: C) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let c: C^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LazilyInstantiated<B>?, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<B>?^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LazilyInstantiated<B>, midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: B, a: A) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Received public let leaf: B^    @Instantiated public let a: A^}
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~LeafP, Instantiable~public~62
	C~~Token~Instantiable~public~
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(engine: Engine, twin: any LeafP, leaf: Instantiator<Leaf>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let twin: any LeafP^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable {^    public init(engine: Engine, twin: any LeafP, anyABuilder: ErasedInstantiator<(), AnyA>, token: Token) {^        self.token = token^        self.anyABuilder = anyABuilder^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Received public let twin: any LeafP^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let token: Token^}
	C~generateMock: .public~Reader~Instantiable~public~76
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, token: Token) {^        self.token = token^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let token: Token^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable {^    public init(reader: Reader, leaf: any LeafP, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let leaf: any LeafP^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~generateMock: .public~A~Instantiable~public~40,41,28,50
	C~~B~Instantiable~public~53,46,5,50
	C~~Second~Instantiable~public~78
	C~~Root~Instantiable~public~53,19
	C~~Mid~Instantiable~public~24,17,66
	C~generateMock: .public~A~Instantiable~public~4,57,14,48
	C~~Mid~Instantiable~public~132,133,0,10
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, a: A) {^        self.a = a^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let a: A^}
	C~~Reader~Instantiable~public~96
	C~generateMock: true~Root~Instantiable~public~3
	S~@Instantiable^public final class Mid: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	R~public protocol Need0: Sendable {}
	R~public protocol Need1: Sendable {}
	R~public final class Note: Sendable {^    public init() {}^}
	C~~Theme~Instantiable, @unchecked Sendable~public~
	C~~Row~Instantiable, @unchecked Sendable~~134
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    init(need0: any Need0, rowBuilder: Instantiator<Row>) {^        self.rowBuilder = rowBuilder^        self.need0 = need0^    }^^    @Instantiated public let need0: any Need0^    @Instantiated public let rowBuilder: Instantiator<Row>^}
	C~~Panel~Instantiable, @unchecked Sendable~~135
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, leaf: Leaf, theme: Theme, panel: Panel, note: Note) {^        self.note = note^        self.panel = panel^        self.theme = theme^        self.leaf = leaf^        self.row = row^    }^^    @Instantiated public let row: Row^    @Instantiated public let leaf: Leaf^    @Received public let theme: Theme^    @Instantiated public let panel: Panel^    @Forwarded public let note: Note^}
	C~~OtherPanel~Instantiable, @unchecked Sendable~~135
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: Instantiator<Screen>, otherPanel: OtherPanel, note: Note) {^        self.note = note^        self.otherPanel = otherPanel^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let otherPanel: OtherPanel^    @Forwarded public let note: Note^}
	C~~Mark~Instantiable, @unchecked Sendable~public~
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondScreenBuilder: Instantiator<Screen>, screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^        self.secondScreenBuilder = secondScreenBuilder^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreenBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~136
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreenBuilder: Instantiator<OtherScreen>, screenBuilder: SendableInstantiator<Screen>, theme: Theme) {^        self.theme = theme^        self.screenBuilder = screenBuilder^        self.otherScreenBuilder = otherScreenBuilder^    }^^    @Instantiated public let otherScreenBuilder: Instantiator<OtherScreen>^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let theme: Theme^}
	M~Shared~~
	M~LibraryA~Shared~
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, theme: Theme, need0: any Need0, panel: Panel) {^        self.panel = panel^        self.need0 = need0^        self.theme = theme^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Received public let theme: Theme^    @Instantiated public let need0: any Need0^    @Instantiated public let panel: Panel^}
	M~LibraryB~Shared~
	C~~OtherPanel~Instantiable, @unchecked Sendable~~137
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(need1: any Need1, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need1 = need1^    }^^    @Instantiated public let need1: any Need1^    @Instantiated public let otherPanel: OtherPanel^}
	M~App~Shared LibraryA LibraryB~
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: LazilyInstantiated<Mark>, secondScreenLazy: LazilyInstantiated<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenLazy = secondScreenLazy^        self.mark = mark^    }^^    @Received public let mark: LazilyInstantiated<Mark>^    @Instantiated public let secondScreenLazy: LazilyInstantiated<Screen>^    @Instantiated public let screen: Screen^}
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~138
	C~fulfillingAdditionalTypes: [Need1.self]~Provider1~Instantiable, Need1, @unchecked Sendable~public~
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screen: Screen, theme: Theme, mark: LazilyInstantiated<Mark>) {^        self.mark = mark^        self.theme = theme^        self.screen = screen^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screen: Screen^    @Instantiated public let theme: Theme^    @Instantiated public let mark: LazilyInstantiated<Mark>^}
	M~Core~~
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(leaf: Leaf, theme: Theme?, need1: any Need1, need0: any Need0) {^        self.need0 = need0^        self.need1 = need1^        self.theme = theme^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Instantiated public let need1: any Need1^    @Instantiated public let need0: any Need0^}
	M~Feature~Core~
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenLazy: LazilyInstantiated<Screen>, need1: any Need1) {^        self.need1 = need1^        self.screenLazy = screenLazy^    }^^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^    @Instantiated public let need1: any Need1^}
	M~App~Core Feature~
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondOtherScreenLazy: LazilyInstantiated<OtherScreen>, otherScreenBuilder: Instantiator<OtherScreen>, word: Note) {^        self.word = word^        self.otherScreenBuilder = otherScreenBuilder^        self.secondOtherScreenLazy = secondOtherScreenLazy^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondOtherScreenLazy: LazilyInstantiated<OtherScreen>^    @Instantiated public let otherScreenBuilder: Instantiator<OtherScreen>^    @Forwarded public let word: Note^}
	C~fulfillingAdditionalTypes: [Need1.self]~Provider1~Instantiable, Need1, @unchecked Sendable~public~112
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenOnceMoreBuilder: Instantiator<Screen>, screenBuilder: SendableInstantiator<Screen>, theme: Theme) {^        self.theme = theme^        self.screenBuilder = screenBuilder^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^    }^^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let theme: Theme^}
	C~~Panel~Instantiable, @unchecked Sendable~~139
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, theme: Theme?, need0Lazy: LazilyInstantiated<any Need0>, panel: Panel) {^        self.panel = panel^        self.need0Lazy = need0Lazy^        self.theme = theme^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let panel: Panel^}
	C~~OtherPanel~Instantiable, @unchecked Sendable~~140
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenLazy: LazilyInstantiated<Screen>, need1Lazy: LazilyInstantiated<any Need1>, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need1Lazy = need1Lazy^        self.screenLazy = screenLazy^    }^^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^    @Instantiated public let need1Lazy: LazilyInstantiated<any Need1>^    @Instantiated public let otherPanel: OtherPanel^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondOtherScreenBuilder: SendableInstantiator<OtherScreen>, otherScreenLazy: LazilyInstantiated<OtherScreen>) {^        self.otherScreenLazy = otherScreenLazy^        self.secondOtherScreenBuilder = secondOtherScreenBuilder^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondOtherScreenBuilder: SendableInstantiator<OtherScreen>^    @Instantiated public let otherScreenLazy: LazilyInstantiated<OtherScreen>^}
	C~fulfillingAdditionalTypes: [Need1.self]~Provider1~Instantiable, Need1, @unchecked Sendable~public~141
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenOnceMoreBuilder: Instantiator<Screen>, screenBuilder: Instantiator<Screen>, theme: Theme) {^        self.theme = theme^        self.screenBuilder = screenBuilder^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^    }^^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let theme: Theme^}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need1: any Need1, need0: any Need0) {^        self.need0 = need0^        self.need1 = need1^    }^^    @Instantiated public let need1: any Need1^    @Instantiated public let need0: any Need0^}
	S~@Instantiable(generateDependencyTree: true, generateMock: .public)^public final class Screen: Instantiable, @unchecked Sendable {^    init(theme: Theme, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.theme = theme^    }^^    @Received public let theme: Theme^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateDependencyTree: true, generateMock: .public~OtherScreen~Instantiable, @unchecked Sendable~~142
	S~@Instantiable(fulfillingAdditionalTypes: [Need0.self])^public final class Provider0: Instantiable, Need0, @unchecked Sendable {^    public init(secondScreenBuilder: SendableInstantiator<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenBuilder = secondScreenBuilder^    }^^    @Instantiated public let secondScreenBuilder: SendableInstantiator<Screen>^    @Instantiated public let screen: Screen^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screen: Screen, theme: Theme) {^        self.theme = theme^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let theme: Theme^}
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    init(need0Lazy: LazilyInstantiated<any Need0>, rowBuilder: Instantiator<Row>) {^        self.rowBuilder = rowBuilder^        self.need0Lazy = need0Lazy^    }^^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let rowBuilder: Instantiator<Row>^}
	S~@Instantiable(generateDependencyTree: true, generateMock: .public)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, theme: Theme?, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.theme = theme^        self.row = row^    }^^    @Instantiated public let row: Row^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondScreenLazy: LazilyInstantiated<Screen>, screenBuilder: Instantiator<Screen>, word: Note) {^        self.word = word^        self.screenBuilder = screenBuilder^        self.secondScreenLazy = secondScreenLazy^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreenLazy: LazilyInstantiated<Screen>^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Forwarded public let word: Note^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screenLazy: SendableLazilyInstantiated<Screen>, theme: Theme) {^        self.theme = theme^        self.screenLazy = screenLazy^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^    @Instantiated public let theme: Theme^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, theme: Theme, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.theme = theme^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Received public let theme: Theme^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~~OtherPanel~Instantiable, @unchecked Sendable~~139
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenLazy: LazilyInstantiated<Screen>, otherPanelBuilder: Instantiator<OtherPanel>) {^        self.otherPanelBuilder = otherPanelBuilder^        self.screenLazy = screenLazy^    }^^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^    @Instantiated public let otherPanelBuilder: Instantiator<OtherPanel>^}
	C~~ThirdPanel~Instantiable, @unchecked Sendable~~140
	S~@Instantiable(generateDependencyTree: true)^public final class ThirdScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: Instantiator<Screen>, thirdPanelBuilder: Instantiator<ThirdPanel>) {^        self.thirdPanelBuilder = thirdPanelBuilder^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let thirdPanelBuilder: Instantiator<ThirdPanel>^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need0.self])^public final class Provider0: Instantiable, Need0, @unchecked Sendable {^    public init(mark: Mark?, secondScreen: Screen, screenLazy: LazilyInstantiated<Screen>) {^        self.screenLazy = screenLazy^        self.secondScreen = secondScreen^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreen: Screen^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(thirdScreenBuilder: Instantiator<ThirdScreen>, screenOnceMoreBuilder: Instantiator<Screen>, screenLazy: SendableLazilyInstantiated<Screen>, theme: Theme, mark: Mark) {^        self.mark = mark^        self.theme = theme^        self.screenLazy = screenLazy^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^        self.thirdScreenBuilder = thirdScreenBuilder^    }^^    @Instantiated public let thirdScreenBuilder: Instantiator<ThirdScreen>^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^    @Instantiated public let theme: Theme^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, theme: Theme?, need0: any Need0, panel: Panel) {^        self.panel = panel^        self.need0 = need0^        self.theme = theme^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Instantiated public let need0: any Need0^    @Instantiated public let panel: Panel^}
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: SendableInstantiator<Screen>, need1: any Need1, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need1 = need1^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let need1: any Need1^    @Instantiated public let otherPanel: OtherPanel^}
	C~~ThirdPanel~Instantiable, @unchecked Sendable~~137
	S~@Instantiable(generateDependencyTree: true)^public final class ThirdScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: Instantiator<Screen>, need1: any Need1, thirdPanel: ThirdPanel) {^        self.thirdPanel = thirdPanel^        self.need1 = need1^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let need1: any Need1^    @Instantiated public let thirdPanel: ThirdPanel^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark, secondOtherScreenBuilder: Instantiator<OtherScreen>, otherScreenLazy: LazilyInstantiated<OtherScreen>, word: Note) {^        self.word = word^        self.otherScreenLazy = otherScreenLazy^        self.secondOtherScreenBuilder = secondOtherScreenBuilder^        self.mark = mark^    }^^    @Received public let mark: Mark^    @Instantiated public let secondOtherScreenBuilder: Instantiator<OtherScreen>^    @Instantiated public let otherScreenLazy: LazilyInstantiated<OtherScreen>^    @Forwarded public let word: Note^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(thirdScreenBuilder: Instantiator<ThirdScreen>, otherScreenLazy: LazilyInstantiated<OtherScreen>, theme: Theme, mark: Mark) {^        self.mark = mark^        self.theme = theme^        self.otherScreenLazy = otherScreenLazy^        self.thirdScreenBuilder = thirdScreenBuilder^    }^^    @Instantiated public let thirdScreenBuilder: Instantiator<ThirdScreen>^    @Instantiated public let otherScreenLazy: LazilyInstantiated<OtherScreen>^    @Instantiated public let theme: Theme^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, panel: Panel) {^        self.panel = panel^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Instantiated public let panel: Panel^}
	C~generateDependencyTree: true~OtherScreen~Instantiable, @unchecked Sendable~~143
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondOtherScreenLazy: LazilyInstantiated<OtherScreen>, otherScreenLazy: LazilyInstantiated<OtherScreen>) {^        self.otherScreenLazy = otherScreenLazy^        self.secondOtherScreenLazy = secondOtherScreenLazy^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondOtherScreenLazy: LazilyInstantiated<OtherScreen>^    @Instantiated public let otherScreenLazy: LazilyInstantiated<OtherScreen>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~144
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, leaf: Leaf, theme: Theme?, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.theme = theme^        self.leaf = leaf^        self.row = row^    }^^    @Instantiated public let row: Row^    @Instantiated public let leaf: Leaf^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: SendableInstantiator<Screen>, otherPanelBuilder: Instantiator<OtherPanel>) {^        self.otherPanelBuilder = otherPanelBuilder^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let otherPanelBuilder: Instantiator<OtherPanel>^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondScreenLazy: LazilyInstantiated<Screen>, screenLazy: LazilyInstantiated<Screen>) {^        self.screenLazy = screenLazy^        self.secondScreenLazy = secondScreenLazy^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreenLazy: LazilyInstantiated<Screen>^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(thirdScreenBuilder: Instantiator<ThirdScreen>, screenOnceMoreBuilder: Instantiator<Screen>, screenBuilder: SendableInstantiator<Screen>, mark: Mark) {^        self.mark = mark^        self.screenBuilder = screenBuilder^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^        self.thirdScreenBuilder = thirdScreenBuilder^    }^^    @Instantiated public let thirdScreenBuilder: Instantiator<ThirdScreen>^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, theme: Theme, need1Lazy: LazilyInstantiated<any Need1>, need0Lazy: LazilyInstantiated<any Need0>) {^        self.need0Lazy = need0Lazy^        self.need1Lazy = need1Lazy^        self.theme = theme^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Received public let theme: Theme^    @Instantiated public let need1Lazy: LazilyInstantiated<any Need1>^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^}
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: SendableInstantiator<Screen>, need1Lazy: LazilyInstantiated<any Need1>) {^        self.need1Lazy = need1Lazy^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let need1Lazy: LazilyInstantiated<any Need1>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenLazy: SendableLazilyInstantiated<Screen>, theme: Theme) {^        self.theme = theme^        self.screenLazy = screenLazy^    }^^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^    @Instantiated public let theme: Theme^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(leaf: Leaf, need0Lazy: LazilyInstantiated<any Need0>, panel: Panel) {^        self.panel = panel^        self.need0Lazy = need0Lazy^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let panel: Panel^}
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenLazy: LazilyInstantiated<Screen>, need0Lazy: LazilyInstantiated<any Need0>, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need0Lazy = need0Lazy^        self.screenLazy = screenLazy^    }^^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let otherPanel: OtherPanel^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondOtherScreen: OtherScreen, otherScreen: OtherScreen, word: Note) {^        self.word = word^        self.otherScreen = otherScreen^        self.secondOtherScreen = secondOtherScreen^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondOtherScreen: OtherScreen^    @Instantiated public let otherScreen: OtherScreen^    @Forwarded public let word: Note^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreenLazy: SendableLazilyInstantiated<OtherScreen>, mark: Mark) {^        self.mark = mark^        self.otherScreenLazy = otherScreenLazy^    }^^    @Instantiated public let otherScreenLazy: SendableLazilyInstantiated<OtherScreen>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true, generateMock: .public)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, leaf: Leaf, theme: Theme?, panel: Panel) {^        self.panel = panel^        self.theme = theme^        self.leaf = leaf^        self.row = row^    }^^    @Instantiated public let row: Row^    @Instantiated public let leaf: Leaf^    @Received(onlyIfAvailable: true) public let theme: Theme?^    @Instantiated public let panel: Panel^}
	C~generateDependencyTree: true, generateMock: .public~OtherScreen~Instantiable, @unchecked Sendable~~143
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark, secondScreenBuilder: Instantiator<Screen>, screenLazy: LazilyInstantiated<Screen>) {^        self.screenLazy = screenLazy^        self.secondScreenBuilder = secondScreenBuilder^        self.mark = mark^    }^^    @Received public let mark: Mark^    @Instantiated public let secondScreenBuilder: Instantiator<Screen>^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenOnceMoreBuilder: Instantiator<Screen>, screenLazy: SendableLazilyInstantiated<Screen>, mark: Mark) {^        self.mark = mark^        self.screenLazy = screenLazy^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^    }^^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^    @Instantiated public let mark: Mark^}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need1Lazy: LazilyInstantiated<any Need1>, need0Lazy: LazilyInstantiated<any Need0>) {^        self.need0Lazy = need0Lazy^        self.need1Lazy = need1Lazy^    }^^    @Instantiated public let need1Lazy: LazilyInstantiated<any Need1>^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark, secondScreenBuilder: Instantiator<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenBuilder = secondScreenBuilder^        self.mark = mark^    }^^    @Received public let mark: Mark^    @Instantiated public let secondScreenBuilder: Instantiator<Screen>^    @Instantiated public let screen: Screen^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, screenAgainBuilder: SendableInstantiator<Screen>, theme: Theme, panel: Panel) {^        self.panel = panel^        self.theme = theme^        self.screenAgainBuilder = screenAgainBuilder^        self.row = row^    }^^    @Instantiated public let row: Row^    @Instantiated public let screenAgainBuilder: SendableInstantiator<Screen>^    @Received public let theme: Theme^    @Instantiated public let panel: Panel^}
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenLazy: LazilyInstantiated<Screen>, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.screenLazy = screenLazy^    }^^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^    @Instantiated public let otherPanel: OtherPanel^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondScreenLazy: LazilyInstantiated<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenLazy = secondScreenLazy^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreenLazy: LazilyInstantiated<Screen>^    @Instantiated public let screen: Screen^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screenOnceMoreBuilder: Instantiator<Screen>, screen: Screen, theme: Theme) {^        self.theme = theme^        self.screen = screen^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^    }^^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screen: Screen^    @Instantiated public let theme: Theme^}
	C~generateDependencyTree: true~Screen~Instantiable, @unchecked Sendable~~135
	S~@Instantiable(fulfillingAdditionalTypes: [Need0.self])^public final class Provider0: Instantiable, Need0, @unchecked Sendable {^    public init(secondScreenBuilder: Instantiator<Screen>, screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^        self.secondScreenBuilder = secondScreenBuilder^    }^^    @Instantiated public let secondScreenBuilder: Instantiator<Screen>^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~145
	C~generateDependencyTree: true~OtherScreen~Instantiable, @unchecked Sendable~~137
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~146
	C~fulfillingAdditionalTypes: [Need1.self]~Provider1~Instantiable, Need1, @unchecked Sendable~public~145
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screen: Screen) {^        self.screen = screen^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screen: Screen^}
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~147
	C~fulfillingAdditionalTypes: [Need1.self]~Provider1~Instantiable, Need1, @unchecked Sendable~public~114
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~148
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screenBuilder: Instantiator<Screen>) {^        self.screenBuilder = screenBuilder^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~144
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screenLazy: LazilyInstantiated<Screen>) {^        self.screenLazy = screenLazy^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^}
	R~public protocol P0: Sendable {}
	R~public protocol P1: Sendable {}
	C~generateDependencyTree: true~S0~Instantiable, @unchecked Sendable~~149
	C~generateDependencyTree: true~S1~Instantiable, @unchecked Sendable~~150
	C~~X0~Instantiable, @unchecked Sendable~public~151
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~152
	S~@Instantiable^public final class X1: Instantiable, @unchecked Sendable {^    public init(s0Builder: SendableInstantiator<S0>, s0: S0) { self.s0 = s0; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: SendableInstantiator<S0>^    @Instantiated public let s0: S0^}
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~153
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s1: S1, s0Builder: Instantiator<S0>, mark: Mark) { self.mark = mark; self.s0Builder = s0Builder; self.s1 = s1 }^    @Instantiated public let s1: S1^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let mark: Mark^}
	R~public protocol PTop: Sendable {}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreenBuilder: Instantiator<OtherScreen>, screenBuilder: SendableInstantiator<Screen>, theme: Theme) {^        self.pTop = pTop^        self.theme = theme^        self.screenBuilder = screenBuilder^        self.otherScreenBuilder = otherScreenBuilder^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreenBuilder: Instantiator<OtherScreen>^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let theme: Theme^}
	M~Top~Feature App~
	C~fulfillingAdditionalTypes: [PTop.self]~FTop~Instantiable, PTop, @unchecked Sendable~public~
	C~isRoot: true~Top~Instantiable, @unchecked Sendable~public~154
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~155,145
	R~public protocol P2: Sendable {}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s1Other: S1, p0: any P0) { self.p0 = p0; self.s1Other = s1Other }^    @Instantiated public let s1Other: S1^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s2Builder: Instantiator<S2>, p1: any P1) { self.p1 = p1; self.s2Builder = s2Builder }^    @Instantiated public let s2Builder: Instantiator<S2>^    @Instantiated public let p1: any P1^}
	C~generateDependencyTree: true~S2~Instantiable, @unchecked Sendable~~156
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, s0Lazy: LazilyInstantiated<S0>, s1Other: S1) { self.s1Other = s1Other; self.s0Lazy = s0Lazy; self.mark = mark }^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^    @Instantiated public let s1Other: S1^}
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~151
	C~~X2~Instantiable, @unchecked Sendable~public~157
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~158
	S~@Instantiable(generateDependencyTree: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, s2OtherBuilder: Instantiator<S2>, mark: Mark) {^        self.pTop = pTop; self.mark = mark; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let pTop: any PTop^    @Instantiated public let s2OtherBuilder: Instantiator<S2>^    @Instantiated public let mark: Mark^}
	C~isRoot: true~Top~Instantiable, @unchecked Sendable~public~159
	M~Middle~~
	R~public protocol Service: Sendable {}
	R~public typealias Refresh = () -> Void
	C~generateDependencyTree: true~Home~Instantiable, @unchecked Sendable~~160
	M~App~Middle~
	C~fulfillingAdditionalTypes: [Service.self]~LocalService~Instantiable, Service, @unchecked Sendable~public~161
	C~~Plain~Instantiable, @unchecked Sendable~public~161
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    public init(otherCellBuilder: Instantiator<Cell>, row: Row, onRefresh: @escaping Refresh) {^        self.onRefresh = onRefresh^        self.row = row^        self.otherCellBuilder = otherCellBuilder^    }^^    @Instantiated public let otherCellBuilder: Instantiator<Cell>^    @Instantiated public let row: Row^    @Forwarded public let onRefresh: Refresh^}
	C~~Row~Instantiable, @unchecked Sendable~public~134
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, plain: Plain, home: Home) {^        self.home = home^        self.plain = plain^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let plain: Plain^    @Instantiated public let home: Home^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~110
	R~public typealias Refresh = @Sendable () -> Void
	R~public final class AnyService: @unchecked Sendable {^    public init(_ service: some Service) {}^}
	C~~LocalService~Instantiable, Service, @unchecked Sendable~public~161
	M~Middle~Base~
	C~generateDependencyTree: true~Home~Instantiable, @unchecked Sendable~~162
	M~App~Base Middle~
	C~~Row~Instantiable, @unchecked Sendable~public~163
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, homeBuilder: Instantiator<Home>) {^        self.homeBuilder = homeBuilder^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let homeBuilder: Instantiator<Home>^}
	R~public final class Outside: @unchecked Sendable {^    public init(onRefresh: @escaping Refresh) {}^}
	R~@Instantiable^extension Outside: Instantiable {^    public static func instantiate(onRefresh: @escaping Refresh) -> Outside { Outside(onRefresh: onRefresh) }^}
	C~generateDependencyTree: true, generateMock: .public~Home~Instantiable, @unchecked Sendable~~164
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    public init(row: Row, onRefresh: @escaping Refresh) {^        self.onRefresh = onRefresh^        self.row = row^    }^^    @Instantiated public let row: Row^    @Forwarded public let onRefresh: Refresh^}
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, homeLazy: LazilyInstantiated<Home>) {^        self.homeLazy = homeLazy^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let homeLazy: LazilyInstantiated<Home>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~110
	C~generateDependencyTree: true, generateMock: .public~Home~Instantiable, @unchecked Sendable~~162
	C~~Row~Instantiable, @unchecked Sendable~public~165
	C~~Cell~Instantiable, @unchecked Sendable~public~166
	R~public typealias Refresh = @Sendable () -> Void^public protocol Service: Sendable {}
	S~@Instantiable^public final class Feed: Instantiable, @unchecked Sendable {^    public init(otherCardBuilder: SendableInstantiator<Card>, row: Row, onRefresh: @escaping Refresh) { self.onRefresh = onRefresh; self.row = row; self.otherCardBuilder = otherCardBuilder }^    @Instantiated public let otherCardBuilder: SendableInstantiator<Card>^    @Instantiated public let row: Row^    @Forwarded public let onRefresh: Refresh^}
	C~~Row~Instantiable, @unchecked Sendable~public~167
	S~@Instantiable^public final class Card: Instantiable, @unchecked Sendable {^    public init(rowBuilder: SendableInstantiator<Row>, service: any Service) { self.service = service; self.rowBuilder = rowBuilder }^    @Instantiated public let rowBuilder: SendableInstantiator<Row>^    @Instantiated(fulfilledByType: "DefaultService") public let service: any Service^}
	C~generateMock: true~Home~Instantiable, @unchecked Sendable~public~168
	C~generateDependencyTree: true, generateMock: .public~Home~Instantiable, @unchecked Sendable~~160
	M~App~Base Middle~Middle
	C~fulfillingAdditionalTypes: [Service.self]~LocalService~Instantiable, Service, @unchecked Sendable~public~169
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, home: Home) {^        self.home = home^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let home: Home^}
	C~~Panel~Instantiable, @unchecked Sendable~public~170,171
	C~~Cell~Instantiable, @unchecked Sendable~public~159,172
	C~~Drawer~Instantiable, @unchecked Sendable~public~173,174
	C~~Shelf~Instantiable, @unchecked Sendable~public~175,172
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~110,176
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~110,176
	C~~Cell~Instantiable, @unchecked Sendable~public~159
	C~~Drawer~Instantiable, @unchecked Sendable~public~172
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~110,177
	C~~Leaf~Instantiable, @unchecked Sendable~public~161
	C~generateDependencyTree: true~Home~Instantiable, @unchecked Sendable~~66
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~110,172
	C~~Holder~Instantiable, @unchecked Sendable~public~178
	C~~Cell~Instantiable, @unchecked Sendable~public~179,172
	R~public final class Mark: @unchecked Sendable {^    public init() {}^}
	R~public typealias Handler = () -> Mark^public typealias SendableHandler = @Sendable () -> Mark
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, cBuilder: SendableInstantiator<C>, bBuilder: SendableInstantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), a: LazilyInstantiated<A>) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), a: LazilyInstantiated<A>) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), otherBuilder: Instantiator<A>, a: SendableLazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: @escaping SendableHandler, readerBuilder: Instantiator<Reader>, c: C, b: B) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.readerBuilder = readerBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let c: C^    @Instantiated public let b: B^    public let renamedMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Handler?) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: Handler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), other: A, aBuilder: SendableInstantiator<A>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf()^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public init(leaf: SendableHandler?) {^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	R~public protocol AP: AnyObject {}
	R~public protocol BP: AnyObject {}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable {^    public init(leaf: @escaping Handler, b: any BP, a: any AP) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let b: any BP^    @Instantiated public let a: any AP^    public let leafMade: Mark^}
	C~fulfillingAdditionalTypes: [AP.self]~A~AP, Instantiable~public~40
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable {^    public init(renamed: @escaping Handler, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    public let renamedMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, readerBuilder: Instantiator<Reader>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(secondBuilder: Instantiator<Second>, anyABuilder: ErasedInstantiator<(), AnyA>, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Second: Instantiable {^    public init(renamed: @escaping Handler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(a: LazilyInstantiated<A>, leaf: @escaping Handler) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, b: LazilyInstantiated<B>) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, anyABuilder: SendableErasedInstantiator<(), AnyA>, c: LazilyInstantiated<C>) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: @escaping SendableHandler) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, otherBuilder: Instantiator<A>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~85
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	C~~A~Instantiable~public~4
	S~@Instantiable^public final class B: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, a: A) {^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable {^    public init(leaf: @escaping Handler) {^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	C~generateDependencyTree: true~Root~Instantiable~public~19
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: @escaping Handler, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: Handler^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^    public let leafMade: Mark^}
	R~public final class Mark: Sendable {^    public init() {}^}
	S~@Instantiable^public final class List: Instantiable, @unchecked Sendable {^    public typealias Handler = @Sendable () -> Mark^^    public init(secondBuilder: Instantiator<A>, aBuilder: SendableInstantiator<A>, onTap: @escaping Handler) {^        self.onTap = onTap^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<A>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let onTap: Handler^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(listreader: ListReader, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.listreader = listreader^    }^^    @Instantiated public let listreader: ListReader^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~~B~Instantiable, @unchecked Sendable~public~24
	C~~ListReader~Instantiable, @unchecked Sendable~public~180
	S~@Instantiable^public final class Grid: Instantiable, @unchecked Sendable {^    public struct Handler: Sendable {^        public init() {}^    }^^    public init(secondBuilder: Instantiator<C>, cBuilder: SendableInstantiator<C>, onTap: Handler) {^        self.onTap = onTap^        self.cBuilder = cBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<C>^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Forwarded public let onTap: Handler^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(gridreader: GridReader, dBuilder: SendableInstantiator<D>) {^        self.dBuilder = dBuilder^        self.gridreader = gridreader^    }^^    @Instantiated public let gridreader: GridReader^    @Instantiated public let dBuilder: SendableInstantiator<D>^}
	C~~D~Instantiable, @unchecked Sendable~public~75
	C~~GridReader~Instantiable, @unchecked Sendable~public~181
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(gridBuilder: Instantiator<Grid>, listBuilder: Instantiator<List>) {^        self.listBuilder = listBuilder^        self.gridBuilder = gridBuilder^    }^^    @Instantiated public let gridBuilder: Instantiator<Grid>^    @Instantiated public let listBuilder: Instantiator<List>^}
	R~public typealias Handler = @Sendable () -> Mark
	S~@Instantiable^public final class List: Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<A>, aBuilder: SendableInstantiator<A>, onTap: @escaping Handler) {^        self.onTap = onTap^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<A>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let onTap: Handler^}
	C~~ListReader~Instantiable, @unchecked Sendable~public~182
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(gridBuilder: Instantiator<Grid>, listBuilder: Instantiator<List>) {^        self.listBuilder = listBuilder^        self.gridBuilder = gridBuilder^    }^^    @Instantiated public let gridBuilder: Instantiator<Grid>^    @Instantiated public let listBuilder: Instantiator<List>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: @escaping Handler, cBuilder: Instantiator<C>) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    @Instantiated public let cBuilder: Instantiator<C>^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping Handler) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, leaf: @escaping Handler, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let reader: Reader^    @Forwarded public let leaf: Handler^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~47
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, a: LazilyInstantiated<A>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^        self.a = a^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable(generateMock: .public)^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Second: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, a: LazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, leaf: @escaping Handler, c: C, b: B) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Forwarded public let leaf: Handler^    @Instantiated public let c: C^    @Instantiated public let b: B^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, second: Second, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let second: Second^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: @escaping Handler) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: Handler?) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), otherBuilder: Instantiator<A>, anyABuilder: ErasedInstantiator<Handler, AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<Handler, AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(generateMock: .public)^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, renamed: SendableHandler?, c: SendableLazilyInstantiated<C>) {^        self.c = c^        self.renamed = renamed^        self.engine = engine^        self.renamedMade = renamed?()^    }^^    @Instantiated public let engine: Engine^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    @Instantiated public let c: SendableLazilyInstantiated<C>^    public let renamedMade: Mark?^}
	C~generateMock: .public~C~Instantiable, @unchecked Sendable~public~0
	S~@Instantiable(generateMock: .public)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>) {^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: B, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: B^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, reader: Reader) {^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: SendableHandler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let renamedMade: Mark?^}
	C~~Mid~Instantiable, @unchecked Sendable~public~183
	R~public final class Engine { public init(route: String) { self.route = route }^^ public let route: String }^public typealias Handler = () -> Void
	S~@Instantiable^public final class T0: Instantiable {^    public init(t2: Instantiator<T2>, t1: Instantiator<T1>, engine: Engine) {^        self.engine = engine^        self.t1 = t1^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t3: Instantiator<T3>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t3 = t3^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t3: Instantiator<T3>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap0: @escaping Handler, t3: Instantiator<T3>) {^        self.t3 = t3^        self.tap0 = tap0^    }^    @Forwarded public let tap0: Handler^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap0: @escaping Handler, t0: Instantiator<T0>, engine: Engine) {^        self.engine = engine^        self.t0 = t0^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t1: Instantiator<T1>, t0: Instantiator<T0>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t0 = t0^        self.t1 = t1^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, engine: Engine) {^        self.engine = engine^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, engine: Engine) {^        self.engine = engine^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>) {^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, engine: Engine, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.engine = engine^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(engine: Engine, tap0: @escaping Handler, t5: Instantiator<T5>) {^        self.t5 = t5^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^    @Instantiated public let t5: Instantiator<T5>^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(t0: Instantiator<T0>, engine: Engine) {^        self.engine = engine^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t5: Instantiator<T5>, t4: Instantiator<T4>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t4 = t4^        self.t5 = t5^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t4: Instantiator<T4>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(tap1: @escaping @Sendable () -> Void, t1: Instantiator<T1>, t3: Instantiator<T3>, engine: Engine) {^        self.engine = engine^        self.t3 = t3^        self.t1 = t1^        self.tap1 = tap1^    }^    @Forwarded public let tap1: @Sendable () -> Void^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^}
	C~~T2~Instantiable~public~184
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap0: @escaping @Sendable () -> Void, tap1: @escaping @Sendable () -> Void, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap1 = tap1^        self.tap0 = tap0^    }^    @Forwarded public let tap0: @Sendable () -> Void^    @Received public let tap1: @Sendable () -> Void^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t2: Instantiator<T2>, t1: Instantiator<T1>, tap1: @escaping @Sendable () -> Void, tap0: @escaping @Sendable () -> Void) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t1 = t1^        self.t2 = t2^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap1: @Sendable () -> Void^    @Forwarded public let tap0: @Sendable () -> Void^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(tap0: @escaping Handler, engine: Engine, t1: Instantiator<T1>) {^        self.t1 = t1^        self.engine = engine^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t0: Instantiator<T0>, engine: Engine) {^        self.engine = engine^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t1: Instantiator<T1>, t0: Instantiator<T0>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t0 = t0^        self.t1 = t1^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(tap0: @escaping Handler, engine: Engine, t1: Instantiator<T1>) {^        self.t1 = t1^        self.engine = engine^        self.tap0 = tap0^    }^    @Forwarded public let tap0: Handler^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t3: Instantiator<T3>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t3 = t3^    }^    @Instantiated public let t3: Instantiator<T3>^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping () -> Void, t4: Instantiator<T4>) {^        self.t4 = t4^        self.tap1 = tap1^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Forwarded public let tap1: () -> Void^    @Instantiated public let t4: Instantiator<T4>^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(t5: Instantiator<T5>, engine: Engine) {^        self.engine = engine^        self.t5 = t5^    }^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(t0: Instantiator<T0>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Received public let tap0: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t1: Instantiator<T1>, tap1: @escaping () -> Void, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t1 = t1^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap1: () -> Void^    @Forwarded public let tap0: Handler^}
	R~public final class Engine { public init(route: String) { self.route = route }^^ public let route: String }
	R~public enum Types { public typealias Handler = () -> Void }
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>) {^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Types.Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(tap1: @escaping () -> Void, t1: Instantiator<T1>, engine: Engine) {^        self.engine = engine^        self.t1 = t1^        self.tap1 = tap1^    }^    @Received public let tap1: () -> Void^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, tap1: @escaping () -> Void) {^        self.tap1 = tap1^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Received public let tap1: () -> Void^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap1: @escaping () -> Void, tap0: @escaping Handler, t3: Instantiator<T3>, engine: Engine) {^        self.engine = engine^        self.t3 = t3^        self.tap0 = tap0^        self.tap1 = tap1^    }^    @Received public let tap1: () -> Void^    @Forwarded public let tap0: Handler^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t0: Instantiator<T0>, tap1: @escaping () -> Void, engine: Engine) {^        self.engine = engine^        self.tap1 = tap1^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Received public let tap1: () -> Void^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t2: Instantiator<T2>, t1: Instantiator<T1>, tap1: @escaping () -> Void, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t1 = t1^        self.t2 = t2^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap1: () -> Void^    @Forwarded public let tap0: Handler^}
	C~generateMock: .public~S0~Instantiable, @unchecked Sendable~~149
	C~generateMock: .public~S1~Instantiable, @unchecked Sendable~~150
	C~generateMock: .public~S2~Instantiable, @unchecked Sendable~~156
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~185
	S~@Instantiable^public final class X1: Instantiable, @unchecked Sendable {^    public init(s1Lazy: LazilyInstantiated<S1>, s0Builder: Instantiator<S0>) { self.s0Builder = s0Builder; self.s1Lazy = s1Lazy }^    @Instantiated public let s1Lazy: LazilyInstantiated<S1>^    @Instantiated public let s0Builder: Instantiator<S0>^}
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~186
	S~@Instantiable(fulfillingAdditionalTypes: [P2.self])^public final class F2: Instantiable, P2, @unchecked Sendable {^    public init(s0Lazy: LazilyInstantiated<S0>, s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder; self.s0Lazy = s0Lazy }^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^    @Instantiated public let s1Builder: Instantiator<S1>^}
	C~generateMock: true~Home~Instantiable, @unchecked Sendable~public~187
	S~@Instantiable^public final class T0: Instantiable {^    public init(engine: Engine, tap0: @escaping () -> Void, t1: Instantiator<T1>, tap1: @escaping () -> Void) {^        self.tap1 = tap1^        self.t1 = t1^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: () -> Void^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap1: () -> Void^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, tap0: @escaping () -> Void, t0: Instantiator<T0>, engine: Engine) {^        self.engine = engine^        self.t0 = t0^        self.tap0 = tap0^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Received public let tap0: () -> Void^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t3: Instantiator<T3>, tap1: @escaping () -> Void, engine: Engine, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.engine = engine^        self.tap1 = tap1^        self.t3 = t3^    }^    @Instantiated public let t3: Instantiator<T3>^    @Received public let tap1: () -> Void^    @Instantiated public let engine: Engine^    @Received public let tap0: () -> Void^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, tap1: @escaping () -> Void, engine: Engine) {^        self.engine = engine^        self.tap1 = tap1^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Received public let tap1: () -> Void^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(engine: Engine, t5: Instantiator<T5>, tap1: @escaping () -> Void, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t5 = t5^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t5: Instantiator<T5>^    @Received public let tap1: () -> Void^    @Received public let tap0: () -> Void^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(engine: Engine, tap1: @escaping () -> Void, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap1 = tap1^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap1: () -> Void^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t5: Instantiator<T5>, t0: Instantiator<T0>, tap1: @escaping () -> Void, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t0 = t0^        self.t5 = t5^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap1: () -> Void^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>) {^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t3: Instantiator<T3>, tap1: @escaping () -> Void) {^        self.tap1 = tap1^        self.t3 = t3^    }^    @Instantiated public let t3: Instantiator<T3>^    @Forwarded public let tap1: () -> Void^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap1: @escaping () -> Void, t4: Instantiator<T4>, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.t4 = t4^        self.tap1 = tap1^    }^    @Received public let tap1: () -> Void^    @Instantiated public let t4: Instantiator<T4>^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(t0: Instantiator<T0>, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t4: Instantiator<T4>, t3: Instantiator<T3>, t2: Instantiator<T2>, tap1: @escaping () -> Void, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t2 = t2^        self.t3 = t3^        self.t4 = t4^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Forwarded public let tap1: () -> Void^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(engine: Engine, tap0: @escaping () -> Void, t1: Instantiator<T1>) {^        self.t1 = t1^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Forwarded public let tap0: () -> Void^    @Instantiated public let t1: Instantiator<T1>^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(engine: Engine, tap0: @escaping () -> Void, t2: Instantiator<T2>) {^        self.t2 = t2^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: () -> Void^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t0: Instantiator<T0>, t1: Instantiator<T1>, engine: Engine) {^        self.engine = engine^        self.t1 = t1^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t1: Instantiator<T1>, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.t1 = t1^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, tap0: @escaping () -> Void, engine: Engine) {^        self.engine = engine^        self.tap0 = tap0^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap0: () -> Void^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, engine: Engine, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.engine = engine^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^    @Received public let tap0: () -> Void^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(engine: Engine, t0: Instantiator<T0>, tap1: @escaping @Sendable () -> Void, t1: Instantiator<T1>, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.t1 = t1^        self.tap1 = tap1^        self.t0 = t0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^    @Received public let tap1: @Sendable () -> Void^    @Instantiated public let t1: Instantiator<T1>^    @Received public let tap0: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t1: Instantiator<T1>, t0: Instantiator<T0>, tap1: @escaping @Sendable () -> Void, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t0 = t0^        self.t1 = t1^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap1: @Sendable () -> Void^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(tap1: @escaping Handler, t2: Instantiator<T2>) {^        self.t2 = t2^        self.tap1 = tap1^    }^    @Received public let tap1: Handler^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap0: @escaping Handler, engine: Engine, t3: Instantiator<T3>) {^        self.t3 = t3^        self.engine = engine^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap0: @escaping Handler, t4: Instantiator<T4>, t1: Instantiator<T1>, engine: Engine) {^        self.engine = engine^        self.t1 = t1^        self.t4 = t4^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(engine: Engine, t0: Instantiator<T0>, t5: Instantiator<T5>) {^        self.t5 = t5^        self.t0 = t0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t5: Instantiator<T5>^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(t0: Instantiator<T0>, engine: Engine, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.engine = engine^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^    @Forwarded public let tap0: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t2: Instantiator<T2>, tap1: @escaping Handler, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t2 = t2^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Forwarded public let tap1: Handler^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(engine: Engine, tap1: @escaping @Sendable () -> Void, t1: Instantiator<T1>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t1 = t1^        self.tap1 = tap1^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Forwarded public let tap1: @Sendable () -> Void^    @Instantiated public let t1: Instantiator<T1>^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(tap1: @escaping @Sendable () -> Void, tap0: @escaping Handler, t2: Instantiator<T2>, engine: Engine) {^        self.engine = engine^        self.t2 = t2^        self.tap0 = tap0^        self.tap1 = tap1^    }^    @Received public let tap1: @Sendable () -> Void^    @Received public let tap0: Handler^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap0: @escaping Handler, t1: Instantiator<T1>, engine: Engine, tap1: @escaping @Sendable () -> Void, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap1 = tap1^        self.engine = engine^        self.t1 = t1^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^    @Received public let tap1: @Sendable () -> Void^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t1: Instantiator<T1>, tap1: @escaping @Sendable () -> Void, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t1 = t1^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap1: @Sendable () -> Void^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(engine: Engine, t1: Instantiator<T1>) {^        self.t1 = t1^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, engine: Engine, t0: Instantiator<T0>) {^        self.t0 = t0^        self.engine = engine^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, tap0: @escaping @Sendable () -> Void) {^        self.tap0 = tap0^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Forwarded public let tap0: @Sendable () -> Void^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t0: Instantiator<T0>, tap0: @escaping @Sendable () -> Void) {^        self.tap0 = tap0^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Received public let tap0: @Sendable () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t2: Instantiator<T2>, t1: Instantiator<T1>, tap0: @escaping @Sendable () -> Void) {^        self.tap0 = tap0^        self.t1 = t1^        self.t2 = t2^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap0: @Sendable () -> Void^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(tap0: @escaping Handler, engine: Engine, t2: Instantiator<T2>) {^        self.t2 = t2^        self.engine = engine^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(engine: Engine, tap0: @escaping Handler, t3: Instantiator<T3>) {^        self.t3 = t3^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, t2: Instantiator<T2>) {^        self.t2 = t2^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(tap0: @escaping Handler, t5: Instantiator<T5>) {^        self.t5 = t5^        self.tap0 = tap0^    }^    @Forwarded public let tap0: Handler^    @Instantiated public let t5: Instantiator<T5>^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(engine: Engine, t0: Instantiator<T0>) {^        self.t0 = t0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t5: Instantiator<T5>, t1: Instantiator<T1>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t1 = t1^        self.t5 = t5^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(engine: Engine, t4: Instantiator<T4>, t1: Instantiator<T1>) {^        self.t1 = t1^        self.t4 = t4^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t1: Instantiator<T1>^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, tap0: @escaping Handler, t4: Instantiator<T4>) {^        self.t4 = t4^        self.tap0 = tap0^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Forwarded public let tap0: Handler^    @Instantiated public let t4: Instantiator<T4>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, tap0: @escaping Handler, engine: Engine) {^        self.engine = engine^        self.tap0 = tap0^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(engine: Engine, tap0: @escaping Handler, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t4: Instantiator<T4>, t2: Instantiator<T2>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t2 = t2^        self.t4 = t4^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t2: Instantiator<T2>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, engine: Engine, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.engine = engine^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, t3: Instantiator<T3>, tap0: @escaping Handler, engine: Engine) {^        self.engine = engine^        self.tap0 = tap0^        self.t3 = t3^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t3: Instantiator<T3>^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap0: @escaping Handler, t3: Instantiator<T3>, engine: Engine) {^        self.engine = engine^        self.t3 = t3^        self.tap0 = tap0^    }^    @Forwarded public let tap0: Handler^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(t5: Instantiator<T5>, t1: Instantiator<T1>) {^        self.t1 = t1^        self.t5 = t5^    }^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t1: Instantiator<T1>^}
	R~public final class Engine: Sendable { public init(route: String) { self.route = route }^^ public let route: String }
	R~public final class Mark: Sendable { public init() {} }
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: SendableInstantiator<B>, mark: Mark) {^        self.mark = mark^        self.b = b^        self.engine = engine^    }^    @Received public let engine: Engine^    @Instantiated public let b: SendableInstantiator<B>^    @Received public let mark: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, a: SendableInstantiator<A>, mark: Mark) {^        self.mark = mark^        self.a = a^        self.engine = engine^    }^    @Received public let engine: Engine^    @Instantiated public let a: SendableInstantiator<A>^    @Forwarded public let mark: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(b: SendableInstantiator<B>, a: SendableInstantiator<A>, engine: Engine, mark: Mark) {^        self.mark = mark^        self.engine = engine^        self.a = a^        self.b = b^    }^    @Instantiated public let b: SendableInstantiator<B>^    @Instantiated public let a: SendableInstantiator<A>^    @Instantiated public let engine: Engine^    @Forwarded public let mark: Mark^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(tap0: @escaping @Sendable () -> Void, engine: Engine, t2: Instantiator<T2>) {^        self.t2 = t2^        self.engine = engine^        self.tap0 = tap0^    }^    @Received public let tap0: @Sendable () -> Void^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap0: @escaping @Sendable () -> Void, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap0 = tap0^    }^    @Received public let tap0: @Sendable () -> Void^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t2: Instantiator<T2>, t0: Instantiator<T0>, tap0: @escaping @Sendable () -> Void) {^        self.tap0 = tap0^        self.t0 = t0^        self.t2 = t2^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: @Sendable () -> Void^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: SendableInstantiator<B>, mark: @escaping @Sendable () -> Void) {^        self.mark = mark^        self.b = b^        self.engine = engine^    }^    @Received public let engine: Engine^    @Instantiated public let b: SendableInstantiator<B>^    @Received public let mark: @Sendable () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, a: SendableInstantiator<A>, mark: @escaping @Sendable () -> Void) {^        self.mark = mark^        self.a = a^        self.engine = engine^    }^    @Received public let engine: Engine^    @Instantiated public let a: SendableInstantiator<A>^    @Forwarded public let mark: @Sendable () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(b: SendableInstantiator<B>, a: SendableInstantiator<A>, engine: Engine, mark: @escaping @Sendable () -> Void) {^        self.mark = mark^        self.engine = engine^        self.a = a^        self.b = b^    }^    @Instantiated public let b: SendableInstantiator<B>^    @Instantiated public let a: SendableInstantiator<A>^    @Instantiated public let engine: Engine^    @Forwarded public let mark: @Sendable () -> Void^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(tap0: @escaping Handler, t1: Instantiator<T1>, engine: Engine) {^        self.engine = engine^        self.t1 = t1^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(t2: Instantiator<T2>, engine: Engine, t0: Instantiator<T0>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t0 = t0^        self.engine = engine^        self.t2 = t2^    }^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t0: Instantiator<T0>) {^        self.t0 = t0^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t0: Instantiator<T0>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t0 = t0^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(engine: Engine, t1: Instantiator<T1>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t1 = t1^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(tap0: @escaping Handler, t4: Instantiator<T4>) {^        self.t4 = t4^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t4: Instantiator<T4>^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(engine: Engine, t5: Instantiator<T5>) {^        self.t5 = t5^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t5: Instantiator<T5>^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(engine: Engine, t0: Instantiator<T0>, t1: Instantiator<T1>) {^        self.t1 = t1^        self.t0 = t0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let t1: Instantiator<T1>^}
	R~public typealias Handler = () -> Void
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>) {^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, tap: @escaping Handler) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class Mid1: Instantiable {^    public init(s: S, tap: @escaping Handler) {^        self.tap = tap^        self.s = s^    }^    @Instantiated public let s: S^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class Mid2: Instantiable {^    public init(s: S, tap: @escaping Handler) {^        self.tap = tap^        self.s = s^    }^    @Instantiated public let s: S^    @Forwarded public let tap: Handler^}
	C~~S~Instantiable~public~188
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(mid2: Instantiator<Mid2>, mid1: Instantiator<Mid1>) {^        self.mid1 = mid1^        self.mid2 = mid2^    }^    @Instantiated public let mid2: Instantiator<Mid2>^    @Instantiated public let mid1: Instantiator<Mid1>^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, engine: Engine, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.engine = engine^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(tap0: @escaping Handler, t2: Instantiator<T2>) {^        self.t2 = t2^        self.tap0 = tap0^    }^    @Forwarded public let tap0: Handler^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t0: Instantiator<T0>, tap0: @escaping Handler, t3: Instantiator<T3>, engine: Engine) {^        self.engine = engine^        self.t3 = t3^        self.tap0 = tap0^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: Handler^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, engine: Engine) {^        self.engine = engine^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(tap0: @escaping Handler, t0: Instantiator<T0>, engine: Engine) {^        self.engine = engine^        self.t0 = t0^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t0: Instantiator<T0>^    @Instantiated public let engine: Engine^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t2: Instantiator<T2>, t1: Instantiator<T1>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t1 = t1^        self.t2 = t2^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, tap0: @escaping Handler, engine: Engine) {^        self.engine = engine^        self.tap0 = tap0^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^}
	C~~T1~Instantiable~public~189
	S~@Instantiable^public final class T3: Instantiable {^    public init(engine: Engine, t4: Instantiator<T4>, t2: Instantiator<T2>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t2 = t2^        self.t4 = t4^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t2: Instantiator<T2>^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(engine: Engine, tap0: @escaping Handler, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, engine: Engine, t3: Instantiator<T3>) {^        self.t3 = t3^        self.engine = engine^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(tap0: @escaping @Sendable () -> Void, t2: Instantiator<T2>, engine: Engine, t0: Instantiator<T0>) {^        self.t0 = t0^        self.engine = engine^        self.t2 = t2^        self.tap0 = tap0^    }^    @Forwarded public let tap0: @Sendable () -> Void^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap0: @escaping @Sendable () -> Void, t3: Instantiator<T3>) {^        self.t3 = t3^        self.tap0 = tap0^    }^    @Received public let tap0: @Sendable () -> Void^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, tap0: @escaping @Sendable () -> Void, engine: Engine) {^        self.engine = engine^        self.tap0 = tap0^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Received public let tap0: @Sendable () -> Void^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(tap0: @escaping @Sendable () -> Void, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap0 = tap0^    }^    @Forwarded public let tap0: @Sendable () -> Void^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t3: Instantiator<T3>, t2: Instantiator<T2>, tap0: @escaping @Sendable () -> Void) {^        self.tap0 = tap0^        self.t2 = t2^        self.t3 = t3^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^    @Instantiated public let t2: Instantiator<T2>^    @Forwarded public let tap0: @Sendable () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, tap: @escaping () -> Void) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class Mid1: Instantiable {^    public init(s: S, tap: @escaping () -> Void) {^        self.tap = tap^        self.s = s^    }^    @Instantiated public let s: S^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class Mid2: Instantiable {^    public init(s: S, tap: @escaping () -> Void) {^        self.tap = tap^        self.s = s^    }^    @Instantiated public let s: S^    @Forwarded public let tap: () -> Void^}
	R~public final class Handler { public init() {} }
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, tap: Handler) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class Mid1: Instantiable {^    public init(s: S, tap: Handler) {^        self.tap = tap^        self.s = s^    }^    @Instantiated public let s: S^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class Mid2: Instantiable {^    public init(s: S, tap: Handler) {^        self.tap = tap^        self.s = s^    }^    @Instantiated public let s: S^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class S: Instantiable {^    public init(b: Instantiator<B>, a: Instantiator<A>) {^        self.a = a^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(tap0: @escaping Handler, t0: Instantiator<T0>) {^        self.t0 = t0^        self.tap0 = tap0^    }^    @Received public let tap0: Handler^    @Instantiated public let t0: Instantiator<T0>^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(t1: Instantiator<T1>, tap0: @escaping Handler, engine: Engine, t4: Instantiator<T4>) {^        self.t4 = t4^        self.engine = engine^        self.tap0 = tap0^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Received public let tap0: Handler^    @Instantiated public let engine: Engine^    @Instantiated public let t4: Instantiator<T4>^}
	S~@Instantiable^public final class T1: Instantiable {^    public init(engine: Engine, tap0: @escaping Handler, t2: Instantiator<T2>) {^        self.t2 = t2^        self.tap0 = tap0^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^    @Instantiated public let t2: Instantiator<T2>^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(tap0: @escaping Handler, tap1: @escaping Handler, engine: Engine, t3: Instantiator<T3>) {^        self.t3 = t3^        self.engine = engine^        self.tap1 = tap1^        self.tap0 = tap0^    }^    @Forwarded public let tap0: Handler^    @Received public let tap1: Handler^    @Instantiated public let engine: Engine^    @Instantiated public let t3: Instantiator<T3>^}
	S~@Instantiable^public final class T3: Instantiable {^    public init(t4: Instantiator<T4>, t1: Instantiator<T1>) {^        self.t1 = t1^        self.t4 = t4^    }^    @Instantiated public let t4: Instantiator<T4>^    @Instantiated public let t1: Instantiator<T1>^}
	S~@Instantiable^public final class T4: Instantiable {^    public init(t5: Instantiator<T5>, engine: Engine, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.engine = engine^        self.t5 = t5^    }^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^}
	S~@Instantiable^public final class T5: Instantiable {^    public init(t0: Instantiator<T0>, tap1: @escaping Handler, engine: Engine, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.engine = engine^        self.tap1 = tap1^        self.t0 = t0^    }^    @Instantiated public let t0: Instantiator<T0>^    @Received public let tap1: Handler^    @Instantiated public let engine: Engine^    @Received public let tap0: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t5: Instantiator<T5>, t2: Instantiator<T2>, t1: Instantiator<T1>, tap1: @escaping Handler, tap0: @escaping Handler) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t1 = t1^        self.t2 = t2^        self.t5 = t5^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t5: Instantiator<T5>^    @Instantiated public let t2: Instantiator<T2>^    @Instantiated public let t1: Instantiator<T1>^    @Forwarded public let tap1: Handler^    @Forwarded public let tap0: Handler^}
	S~@Instantiable^public final class T0: Instantiable {^    public init(tap0: @escaping () -> Void, engine: Engine, t1: Instantiator<T1>, tap1: @escaping @Sendable () -> Void) {^        self.tap1 = tap1^        self.t1 = t1^        self.engine = engine^        self.tap0 = tap0^    }^    @Received public let tap0: () -> Void^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^    @Received public let tap1: @Sendable () -> Void^}
	S~@Instantiable^public final class T2: Instantiable {^    public init(t1: Instantiator<T1>, tap1: @escaping @Sendable () -> Void, engine: Engine, t0: Instantiator<T0>, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.t0 = t0^        self.engine = engine^        self.tap1 = tap1^        self.t1 = t1^    }^    @Instantiated public let t1: Instantiator<T1>^    @Received public let tap1: @Sendable () -> Void^    @Instantiated public let engine: Engine^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap0: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, t1: Instantiator<T1>, t0: Instantiator<T0>, tap1: @escaping @Sendable () -> Void, tap0: @escaping () -> Void) {^        self.tap0 = tap0^        self.tap1 = tap1^        self.t0 = t0^        self.t1 = t1^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let t1: Instantiator<T1>^    @Instantiated public let t0: Instantiator<T0>^    @Forwarded public let tap1: @Sendable () -> Void^    @Forwarded public let tap0: () -> Void^}
	R~public protocol AlphaService: Sendable {}
	R~public final class ZetaService: AlphaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^extension ZetaService {^    public static func mock() -> ZetaService { ZetaService() }^}
	M~Home~Base~
	C~fulfillingAdditionalTypes: [AlphaService.self]~MidService~Instantiable, AlphaService~public~
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~190
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~190
	R~public protocol MidService: Sendable {}
	R~public protocol BetaService: Sendable {}
	C~fulfillingAdditionalTypes: [MidService.self, BetaService.self]~AlphaService~Instantiable, MidService, BetaService~public~
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self], mockOnly: true)^public final class ZetaService: MidService, BetaService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}^#endif
	C~~HolderInner~Instantiable~public~191
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~192
	M~Outer~Base Home~
	C~isRoot: true~OuterRoot~Instantiable~public~193
	R~public protocol ZetaService: Sendable {}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self])^open class AlphaService: Instantiable, ZetaService, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^public final class MidService: AlphaService, @unchecked Sendable {^    public override init() { super.init() }^    public static func mock() -> MidService { MidService() }^}
	C~~ZzzInner~Instantiable~public~194
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~195,196
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self])^open class ZetaService: Instantiable, MidService, BetaService, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^public final class AlphaService: ZetaService, @unchecked Sendable {^    public override init() { super.init() }^    public static func mock() -> AlphaService { AlphaService() }^}
	C~generateMock: true~ZzzInner~Instantiable~public~197
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~198,196
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~198,196
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self])^open class MidService: Instantiable, ZetaService, BetaService, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^public final class AlphaService: MidService, @unchecked Sendable {^    public override init() { super.init() }^    public static func mock() -> AlphaService { AlphaService() }^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~199
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~199
	M~Lower~Base~
	C~fulfillingAdditionalTypes: [AlphaService.self]~ZetaService~Instantiable, AlphaService~public~
	M~Middle~Base Lower~
	R~public final class MidService: AlphaService, BetaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self], mockOnly: true)^extension MidService {^    public static func mock() -> MidService { MidService() }^}
	M~Home~Base Lower Middle~
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~198
	M~Outer~Base Lower Middle Home~
	C~isRoot: true~OuterRoot~Instantiable~public~200
	C~fulfillingAdditionalTypes: [ZetaService.self, BetaService.self]~AlphaService~Instantiable, ZetaService, BetaService~public~
	R~public final class MidService: ZetaService, BetaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self], mockOnly: true)^extension MidService {^    public static func mock() -> MidService { MidService() }^}
	C~generateMock: true~ScreenInner~Instantiable~public~201
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~202
	M~Home~~
	C~~HolderInner~Instantiable~public~203
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~192
	M~Outer~Home~
	C~fulfillingAdditionalTypes: [AlphaService.self, BetaService.self]~MidService~Instantiable, AlphaService, BetaService~public~
	S~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self], mockOnly: true)^public final class ZetaService: AlphaService, BetaService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~204
	C~isRoot: true~OuterRoot~Instantiable~public~205
	C~fulfillingAdditionalTypes: [MidService.self]~AlphaService~Instantiable, MidService~public~
	R~public final class ZetaService: MidService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^extension ZetaService {^    public static func mock() -> ZetaService { ZetaService() }^}
	C~~Holder~Instantiable~public~206
	C~generateDependencyTree: true~Screen~Instantiable~public~179
	C~fulfillingAdditionalTypes: [ZetaService.self]~AlphaService~Instantiable, ZetaService~public~
	C~generateMock: true~AardvarkInner~Instantiable~public~207
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~208
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~208
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self], mockOnly: true)^public final class ZetaService: AlphaService, BetaService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}^#endif
	C~generateMock: true~HolderInner~Instantiable~public~209
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: MidService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: HolderInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: MidService^}
	C~~AardvarkInner~Instantiable~public~207
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~208
	C~isRoot: true~OuterRoot~Instantiable~public~210
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self])^open class MidService: Instantiable, ZetaService, @unchecked Sendable {^    public init() {}^}
	C~generateMock: true~ZzzInner~Instantiable~public~207
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~196
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~196
	S~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self], mockOnly: true)^public final class MidService: ZetaService, BetaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}
	C~generateMock: true~ZzzInner~Instantiable~public~191
	S~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self], mockOnly: true)^public final class MidService: AlphaService, BetaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}
	C~~ScreenInner~Instantiable~public~211
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ScreenInner, service: any AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: any AlphaService^}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self], mockOnly: true)^extension AlphaService {^    public static func mock() -> AlphaService { AlphaService() }^}
	C~generateMock: true~AardvarkInner~Instantiable~public~212
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: AardvarkInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: any ZetaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: AardvarkInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: any ZetaService^}
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^public final class AlphaService: MidService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}^#endif
	C~generateMock: true~AardvarkInner~Instantiable~public~213
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: AardvarkInner, service: (any MidService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(onlyIfAvailable: true) public let service: (any MidService)?^}
	C~~ZzzInner~Instantiable~public~214
	C~isRoot: true~AppRoot~Instantiable~public~215,196
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~198
	C~fulfillingAdditionalTypes: [ZetaService.self]~MidService~Instantiable, ZetaService~public~
	R~public final class AlphaService: ZetaService, BetaService {^    public init() {}^}
	C~generateMock: true~HolderInner~Instantiable~public~212
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "MidService") public let service: any ZetaService^}
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self], mockOnly: true)^public final class AlphaService: MidService, BetaService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}^#endif
	C~fulfillingAdditionalTypes: [MidService.self, BetaService.self]~ZetaService~Instantiable, MidService, BetaService~public~
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~216
	C~~ScreenInner~Instantiable~public~209
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~217,202
	S~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^public final class ZetaService: AlphaService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~218
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~218
	C~fulfillingAdditionalTypes: [MidService.self]~ZetaService~Instantiable, MidService~public~
	S~@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self], mockOnly: true)^public final class AlphaService: MidService, BetaService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}
	C~~HolderInner~Instantiable~public~219
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: ErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any MidService>^}
	S~@Instantiable(generateDependencyTree: true)^public final class HolderOuter: Instantiable {^    public init(holder: HolderInner, service: ErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any MidService>^}
	C~generateMock: true~ScreenInner~Instantiable~public~220
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ScreenInner, service: LazilyInstantiated<any ZetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: LazilyInstantiated<any ZetaService>^}
	C~~AardvarkInner~Instantiable~public~221
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~222,208
	S~@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self], mockOnly: true)^public final class ZetaService: MidService, BetaService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}
	C~generateMock: true~ScreenInner~Instantiable~public~223
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ScreenInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: any BetaService^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let mid: Mid^}
	C~~Mid~Instantiable, @unchecked Sendable~public~0
	C~~B~Instantiable, @unchecked Sendable~public~24,18
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~131,19
	C~~Mid~Instantiable, @unchecked Sendable~public~24,21
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~13,27
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~6,19
	C~~Mid~Instantiable, @unchecked Sendable~public~6,0
	C~~Reader~Instantiable, @unchecked Sendable~public~8
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~11,3
	C~~Mid~Instantiable, @unchecked Sendable~public~11,23,13
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, a: A) {^        self.a = a^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let a: A^}
	C~~Reader~Instantiable, @unchecked Sendable~public~90
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: A?, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<A>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,18
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~60,19
	C~~Mid~Instantiable, @unchecked Sendable~public~66,0,10
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<A>?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<A>?^    @Instantiated public let b: LazilyInstantiated<B>^}
	C~~Second~Instantiable, @unchecked Sendable~public~9
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, b: B) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~103
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,224
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<B>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<B>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self) public let renamed: Instantiator<B>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,18
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~33,19
	C~~B~Instantiable~public~24,66
	C~~Mid~Instantiable~public~24,17,30
	S~@Instantiable^public final class A: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: Leaf, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Instantiator<Leaf>, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,45
	C~~B~Instantiable, @unchecked Sendable~public~66,23
	C~~Mid~Instantiable, @unchecked Sendable~public~30,0,4
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, b: LazilyInstantiated<B>) {^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~4,5,9
	C~~Mid~Instantiable, @unchecked Sendable~public~11,16
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(second: Second, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, leaf: Instantiator<A>, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: LazilyInstantiated<Leaf>, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: LazilyInstantiated<Leaf>, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~66,0,4
	C~fulfillingAdditionalTypes: [LeafP.self]~Leaf~LeafP, Instantiable~public~0
	C~~A~Instantiable~public~4,27
	C~~B~Instantiable~public~66,0,7
	C~~Mid~Instantiable~public~33,24,21
	S~@Instantiable^public final class B: Instantiable {^    public init(secondBuilder: Instantiator<Second>, leaf: LazilyInstantiated<A>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Instantiator<A>, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, leaf: B) {^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let leaf: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>, leaf: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, b: LazilyInstantiated<B>) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~33,24,17
	C~~A~Instantiable~public~117,4
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable~public~0,18
	C~~Reader~Instantiable~public~103
	C~~Mid~Instantiable~public~74,0,4
	S~@Instantiable^public final class A: Instantiable {^    public init(bBuilder: Instantiator<B>, leaf: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: LazilyInstantiated<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable {^    public init(reader: Reader, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: LeafP) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: LeafP^}
	C~~B~Instantiable, @unchecked Sendable~public~225,23
	C~~Mid~Instantiable, @unchecked Sendable~public~6,24,21
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<Leaf>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<A>?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<A>, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self) public let renamed: Instantiator<A>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~31,45
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~30,3
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,45
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable~public~4,18
	C~~B~Instantiable~public~6,24
	C~~Reader~Instantiable~public~9
	C~~Mid~Instantiable~public~74,24,17
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<A>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<A>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable~public~4,5
	C~~B~Instantiable~public~24,6,28
	C~~Second~Instantiable~public~8
	C~~Mid~Instantiable~public~24,21,74
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable {^    public init(readerBuilder: Instantiator<Reader>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(second: Second, leaf: LazilyInstantiated<A>, a: A) {^        self.a = a^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: LeafP, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~4
	C~~B~Instantiable, @unchecked Sendable~public~24,28
	C~~Second~Instantiable, @unchecked Sendable~public~99
	C~~Mid~Instantiable, @unchecked Sendable~public~6,23,10,5
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, a: A) {^        self.a = a^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, other: A, aBuilder: SendableInstantiator<A>, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	C~~A~Instantiable~public~21,18
	C~~B~Instantiable~public~0,28
	C~~Reader~Instantiable~public~25
	C~isRoot: true~Root~Instantiable~public~3,11
	C~~Mid~Instantiable~public~16,31
	S~@Instantiable^public final class A: Instantiable {^    public init(reader: Reader, b: B) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable {^    public init(second: Second, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: Instantiator<A>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable~public~4,29
	C~~B~Instantiable~public~0,45
	C~isRoot: true~Root~Instantiable~public~30,3
	C~~Mid~Instantiable~public~16
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: Instantiator<Leaf>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received public let leaf: Instantiator<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: Leaf?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(mid: Mid, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~24,103
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~131,3
	C~~Mid~Instantiable, @unchecked Sendable~public~24,27
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, a: A) {^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,3
	C~~Mid~Instantiable, @unchecked Sendable~public~117,23,13
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable~public~24,5,28
	C~isRoot: true~Root~Instantiable~public~11,16,17
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, a: LazilyInstantiated<A>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,9
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,22
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~6,23,10
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10
	C~~A~Instantiable, @unchecked Sendable~public~117,4
	C~~Mid~Instantiable, @unchecked Sendable~public~12,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, leaf: B, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: B^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~~Reader~Instantiable, @unchecked Sendable~public~226
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (any AbsentP)?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, leaf: Instantiator<Leaf>?, a: A) {^        self.a = a^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable~public~12,4,18
	C~~B~Instantiable~public~0,7
	C~~Reader~Instantiable~public~34
	C~~Second~Instantiable~public~34
	C~~Mid~Instantiable~public~117,16,17
	C~~A~Instantiable, @unchecked Sendable~public~31,28
	C~~B~Instantiable, @unchecked Sendable~public~23,34
	C~~Mid~Instantiable, @unchecked Sendable~public~23
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~B~Instantiable~public~0,18
	C~isRoot: true~Root~Instantiable~public~73,0,4
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<B>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,27
	C~~Mid~Instantiable, @unchecked Sendable~public~33,0
	C~~A~Instantiable, @unchecked Sendable~public~31,37
	C~~Mid~Instantiable, @unchecked Sendable~public~33,23,13
	C~~A~Instantiable, @unchecked Sendable~public~4,5
	C~~A~Instantiable, @unchecked Sendable~public~13,36
	C~~B~Instantiable, @unchecked Sendable~public~24,5
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~74,19
	C~~Mid~Instantiable, @unchecked Sendable~public~74,16,31
	C~~B~Instantiable, @unchecked Sendable~public~24,5,28
	C~~Reader~Instantiable, @unchecked Sendable~public~104
	C~~Mid~Instantiable, @unchecked Sendable~public~131,23
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, leaf: SendableLazilyInstantiated<Leaf>, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, reader: Reader, b: B) {^        self.b = b^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let reader: Reader^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,5
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~117,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~21,18
	C~~Mid~Instantiable, @unchecked Sendable~public~30,16,31
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<B>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,5
	C~~Mid~Instantiable, @unchecked Sendable~public~6,16,17
	C~~B~Instantiable, @unchecked Sendable~public~6,24
	C~~Reader~Instantiable, @unchecked Sendable~public~227
	C~~Second~Instantiable, @unchecked Sendable~public~8
	C~~Mid~Instantiable, @unchecked Sendable~public~38,0,4,18
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(a: A, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<A>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^}
	C~~A~Instantiable~public~4,18,25
	C~~B~Instantiable~public~0,11
	C~~Reader~Instantiable~public~22
	C~~Mid~Instantiable~public~24,21,11
	S~@Instantiable^public final class A: Instantiable {^    public init(renamed: Instantiator<A>, reader: Reader, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.reader = reader^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self) public let renamed: Instantiator<A>^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: Instantiator<A>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Instantiator<A>, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Instantiator<A>^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~Mid~Instantiable~public~228,0,4
	S~@Instantiable^public final class B: Instantiable {^    public init(reader: Reader, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: B?) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<A>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable~public~31,5
	C~~B~Instantiable~public~33,0
	C~~Mid~Instantiable~public~74,0,10
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~229,19
	C~~Mid~Instantiable, @unchecked Sendable~public~6,0,10
	C~~A~Instantiable, @unchecked Sendable~public~117,31
	C~~B~Instantiable, @unchecked Sendable~public~23,7
	C~~Mid~Instantiable, @unchecked Sendable~public~15,0,5
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, leaf: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^}
	C~~A~Instantiable~public~4,28
	C~~B~Instantiable~public~24,33
	C~isRoot: true~Root~Instantiable~public~24,21,230,231,5
	C~~B~Instantiable, @unchecked Sendable~public~33,0,28
	C~~Mid~Instantiable, @unchecked Sendable~public~66,24,21
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~4
	C~~B~Instantiable, @unchecked Sendable~public~0,27
	C~~Mid~Instantiable, @unchecked Sendable~public~6,23,10,18
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, other: A, aBuilder: SendableInstantiator<A>, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,11
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10,25
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<A>, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self) public let renamed: Instantiator<A>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~66,0
	C~~Mid~Instantiable, @unchecked Sendable~public~60,0,4
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: B, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~generateMock: .public~A~Instantiable~public~40,5,48
	C~~B~Instantiable~public~41,46
	C~~Mid~Instantiable~public~0,44
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, leaf: Leaf) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, anyABuilder: SendableErasedInstantiator<(), AnyA>, c: SendableLazilyInstantiated<C>) {^        self.c = c^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public init(reader: Reader, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~40,66,5,232
	C~~B~Instantiable, @unchecked Sendable~public~0,233,50
	C~~Mid~Instantiable, @unchecked Sendable~public~43,33
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~13,60,90
	C~~B~Instantiable, @unchecked Sendable~public~54,50
	C~~C~Instantiable, @unchecked Sendable~public~0,52
	C~~Root~Instantiable, @unchecked Sendable~public~0,10
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~13,60,50
	C~~B~Instantiable, @unchecked Sendable~public~54,39,86,50
	C~~Root~Instantiable, @unchecked Sendable~public~3,84
	C~~Mid~Instantiable, @unchecked Sendable~public~16,60,18
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, readerBuilder: Instantiator<Reader>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: B?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, leaf: B?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let mid: Mid^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(b: B, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let b: B^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(c: C, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.engine = engine^    }^^    @Instantiated public let c: C^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~0,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~12,16,17
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,33
	C~~Mid~Instantiable, @unchecked Sendable~public~24,83
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Leaf?, a: A) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let renamed: Leaf?^    @Instantiated public let a: A^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~21,28
	C~~Mid~Instantiable, @unchecked Sendable~public~225,0,4
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: A) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: A^}
	C~~A~Instantiable, @unchecked Sendable~public~31,27
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~23
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~117,19
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10,34
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,5,98
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~38,19
	C~~Mid~Instantiable, @unchecked Sendable~public~38,0,10
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(renamed: A?, readerBuilder: Instantiator<Reader>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: A.self, onlyIfAvailable: true) public let renamed: A?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: SendableLazilyInstantiated<A>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(other: A, aBuilder: Instantiator<A>, leaf: SendableLazilyInstantiated<A>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,18
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~38,3
	C~~Mid~Instantiable, @unchecked Sendable~public~24,22
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: SendableLazilyInstantiated<A>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>?, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<A>?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, readerBuilder: Instantiator<Reader>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: Leaf?) {^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~31,9
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,76
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: A?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: LeafP) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LeafP^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~13
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~74,3
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,76
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: LeafP) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LeafP^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,22
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,38
	C~~Mid~Instantiable, @unchecked Sendable~public~24,21,38
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~4,34
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,12
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: B?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: B, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let mid: Mid^}
	C~~A~Instantiable, @unchecked Sendable~public~21
	C~~B~Instantiable, @unchecked Sendable~public~0,2
	C~~Mid~Instantiable, @unchecked Sendable~public~23,71
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: Leaf?) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Leaf?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf?.self, onlyIfAvailable: true) public let renamed: Leaf?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,32
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,60
	C~~Mid~Instantiable, @unchecked Sendable~public~16,83
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: (any AbsentP)?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Leaf?, a: LazilyInstantiated<A>) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let renamed: Leaf?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~73,24
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: A, leaf: Leaf?) {^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let a: A^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,38
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,98
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<A>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: A?, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: A.self, onlyIfAvailable: true) public let renamed: A?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,76
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,74
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,74
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable~public~0,5
	C~isRoot: true~Root~Instantiable~public~30,19
	C~~Mid~Instantiable~public~66,0,10
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(other: A, aBuilder: Instantiator<A>, leaf: Leaf) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Leaf^}
	C~~B~Instantiable, @unchecked Sendable~public~23,27,28
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10,66
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, leaf: LazilyInstantiated<any LeafP>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~31,18,104
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,117
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,12
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, reader: Reader, b: LazilyInstantiated<B>) {^        self.b = b^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let reader: Reader^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable~public~31,18
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable~public~0,7
	C~~Second~Instantiable~public~76
	C~isRoot: true~Root~Instantiable~public~3,74
	S~@Instantiable^public final class A: Instantiable {^    public init(reader: Reader, b: LazilyInstantiated<B>) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable {^    public init(secondBuilder: Instantiator<Second>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~21,80,28
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,100,101
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(second: Second, renamed: LeafP?, b: B) {^        self.b = b^        self.renamed = renamed^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, leaf0: LeafP, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf0 = leaf0^        self.leaf = leaf^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafP.self) public let leaf: LeafP^    @Instantiated public let leaf0: LeafP^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,5,28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,73
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,73
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<Leaf>?, a: LazilyInstantiated<A>) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true) public let renamed: Instantiator<Leaf>?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~24,7
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,12
	C~~Mid~Instantiable, @unchecked Sendable~public~23,34
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, a: A) {^        self.a = a^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: B, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,28
	C~~Mid~Instantiable, @unchecked Sendable~public~23,76
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,80
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: LeafP?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~21,28
	C~~Second~Instantiable, @unchecked Sendable~public~42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~15,19
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,104
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, b: B) {^        self.b = b^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,15
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,104
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~12,19
	C~~Mid~Instantiable, @unchecked Sendable~public~23,14
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: B) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,99
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10,98
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: A?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: A.self, onlyIfAvailable: true) public let renamed: A?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: B, a: A) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~4,9
	C~~Mid~Instantiable, @unchecked Sendable~public~229,16,31
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: A?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>, leaf: A?) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated(onlyIfAvailable: true) public let leaf: A?^}
	C~~B~Instantiable, @unchecked Sendable~public~23,76
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>, leaf: LeafP) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: LeafP^}
	C~~B~Instantiable, @unchecked Sendable~public~23,5,28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,10,60
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,5,37
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,60
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, readerBuilder: Instantiator<Reader>, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~103
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~228,19
	C~~Mid~Instantiable, @unchecked Sendable~public~24,34
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: B?) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~21,103
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~228,3
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<B>?^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: B?) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~31
	C~~B~Instantiable, @unchecked Sendable~public~0,32
	C~~Reader~Instantiable, @unchecked Sendable~public~76
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,74
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,5
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: (any AbsentP)?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,8
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,9
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<A>?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<A>?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: A?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,28
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~23,18
	C~~Mid~Instantiable, @unchecked Sendable~public~16,80
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(reader: Reader, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: LeafP?, a: LazilyInstantiated<A>) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~0,5
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,34
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,76
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,79
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (any LeafP)?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable~public~4,34
	C~~Mid~Instantiable~public~16,76
	C~~A~Instantiable~public~21,5,9
	C~isRoot: true~Root~Instantiable~public~6,19
	C~~Mid~Instantiable~public~225,16,31
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: A?, readerBuilder: Instantiator<Reader>, b: B) {^        self.b = b^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>, leaf: A) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: A^}
	C~~Reader~Instantiable, @unchecked Sendable~public~42
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~117,3
	C~~Mid~Instantiable, @unchecked Sendable~public~0,34
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable~public~21
	C~~Second~Instantiable~public~37
	C~isRoot: true~Root~Instantiable~public~73,19
	C~~Mid~Instantiable~public~33,0,10
	S~@Instantiable^public final class B: Instantiable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: Leaf?) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(other: A, aBuilder: Instantiator<A>, leaf: LazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,37
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,45
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: LazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,18,32
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,60
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: (any AbsentP)?, reader: Reader, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~24,35
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: Instantiator<B>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<B>?, a: A) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self, onlyIfAvailable: true) public let renamed: Instantiator<B>?^    @Instantiated public let a: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,234
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<A>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<A>.self, onlyIfAvailable: true) public let renamed: Instantiator<A>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,14
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, a: LazilyInstantiated<A>) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,22
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,225
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,98
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<A>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: A, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: A^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: A?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: A.self, onlyIfAvailable: true) public let renamed: A?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,34
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable~public~24,28
	C~isRoot: true~Root~Instantiable~public~12,19
	C~~Mid~Instantiable~public~0,10,14
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable {^    public init(second: Second, a: A) {^        self.a = a^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: B) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: B^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(renamed: B?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable~public~21,76
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable~public~0,32
	C~~Mid~Instantiable~public~24,17,74
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: LeafP?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LeafP?^    @Instantiated public let b: B^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable {^    public init(leaf: (any AbsentP)?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: LeafP, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~21,9
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,235
	C~~Mid~Instantiable, @unchecked Sendable~public~0,236
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~0,14
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,12
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(renamed: B?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: B, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,104
	C~~Mid~Instantiable, @unchecked Sendable~public~24,237
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, a: A) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B?.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~4,131,18
	C~~B~Instantiable, @unchecked Sendable~public~23,42
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, leaf: Instantiator<B>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let leaf: Instantiator<B>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<B>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable~public~4,9
	C~isRoot: true~Root~Instantiable~public~11,19
	C~~Mid~Instantiable~public~24,21
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: A?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(secondBuilder: Instantiator<Second>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<A>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(b: B, a: A) {^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,32
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (any AbsentP)?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,37
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~31,27
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,80
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: LeafP?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,99
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,32
	C~~Mid~Instantiable, @unchecked Sendable~public~16,34
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~isRoot: true~Root~Instantiable~public~74,3
	C~~Mid~Instantiable~public~16,31,79
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(mid: Mid, leaf: LeafP) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: LeafP^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: (any LeafP)?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,79
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (any LeafP)?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,5,28
	C~~Mid~Instantiable, @unchecked Sendable~public~225,0
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: A) {^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: A^}
	C~~A~Instantiable, @unchecked Sendable~public~13,5,42
	C~~B~Instantiable, @unchecked Sendable~public~131,0
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>?, readerBuilder: Instantiator<Reader>, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<B>?^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: Instantiator<A>, leaf: Instantiator<B>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Instantiator<B>^}
	C~~Reader~Instantiable~public~80
	C~~Mid~Instantiable~public~74,24,21
	S~@Instantiable^public final class A: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, b: LazilyInstantiated<B>) {^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(b: B, a: A, leaf: LeafP) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^    @Instantiated public let leaf: LeafP^}
	C~~A~Instantiable, @unchecked Sendable~public~21,73,18
	C~~B~Instantiable, @unchecked Sendable~public~23,45
	C~~A~Instantiable, @unchecked Sendable~public~13,34
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~0,28
	C~~Mid~Instantiable, @unchecked Sendable~public~15,24,21
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: B?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(second: Second, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: B, a: A, leaf: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^}
	C~~B~Instantiable, @unchecked Sendable~public~0,36,28
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,73
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(second: Second, leaf: SendableLazilyInstantiated<Leaf>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,60
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: Instantiator<B>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~31,28
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(second: Second, b: LazilyInstantiated<B>) {^        self.b = b^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let b: LazilyInstantiated<B>^}
	C~~A~Instantiable~public~4,18
	C~isRoot: true~Root~Instantiable~public~19,33
	C~~Mid~Instantiable~public~24,66
	S~@Instantiable^public final class A: Instantiable {^    public init(reader: Reader, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: LazilyInstantiated<Leaf>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Leaf, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~13,79
	C~~B~Instantiable, @unchecked Sendable~public~24,7
	C~~Mid~Instantiable, @unchecked Sendable~public~74,24
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: (any LeafP)?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: A, leaf: LeafP) {^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: LeafP^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,9
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: A?) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated(onlyIfAvailable: true) public let leaf: A?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: A?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,15
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,34
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B?, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~30,4,28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~23,13
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, bBuilder: Instantiator<B>, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,74
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafP^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,8
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,22
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<A>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<A>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<A>?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable~public~31,28
	C~isRoot: true~Root~Instantiable~public~3,12
	C~~Mid~Instantiable~public~16,34
	S~@Instantiable^public final class A: Instantiable {^    public init(second: Second, b: LazilyInstantiated<B>) {^        self.b = b^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: B, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: B?, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,2
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable~public~3,225
	C~~Mid~Instantiable~public~0,98
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: A, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: A^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(renamed: A?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: A.self, onlyIfAvailable: true) public let renamed: A?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,17,104
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(reader: Reader, leaf: Leaf, a: A) {^        self.a = a^        self.leaf = leaf^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let leaf: Leaf^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~31,2
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~73,3
	C~~Mid~Instantiable, @unchecked Sendable~public~66,23
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: Leaf?) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: Leaf) {^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: Leaf^}
	C~~A~Instantiable~public~31,18,32
	C~~Reader~Instantiable~public~98
	C~~Mid~Instantiable~public~6,0,4
	S~@Instantiable^public final class A: Instantiable {^    public init(leaf: (any AbsentP)?, reader: Reader, b: LazilyInstantiated<B>) {^        self.b = b^        self.reader = reader^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let reader: Reader^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: A, leaf: B) {^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: B^}
	C~~A~Instantiable~public~66,31
	C~~B~Instantiable~public~0,83,28
	C~~Mid~Instantiable~public~66,0
	S~@Instantiable^public final class A: Instantiable {^    public init(b: LazilyInstantiated<B>, leaf: Leaf) {^        self.leaf = leaf^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class B: Instantiable {^    public init(second: Second, renamed: Leaf?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let renamed: Leaf?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(aBuilder: Instantiator<A>, leaf: Leaf) {^        self.leaf = leaf^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: Leaf^}
	C~~B~Instantiable~public~0,32
	C~isRoot: true~Root~Instantiable~public~6,16,31
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: (any AbsentP)?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>, leaf: LazilyInstantiated<A>) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: LazilyInstantiated<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~12,0,4
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: B) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: B^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,66
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,66
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~21,104
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~12,3
	C~~Mid~Instantiable, @unchecked Sendable~public~24,14
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: B) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, a: A) {^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let a: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,14
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~0,103
	C~~Reader~Instantiable, @unchecked Sendable~public~80
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,5
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<B>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~B~Instantiable~public~24,32
	C~isRoot: true~Root~Instantiable~public~228,19
	C~~Mid~Instantiable~public~16,31,34
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: (any AbsentP)?, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated public let a: A^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: B?) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: B?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~21,5
	C~~Mid~Instantiable, @unchecked Sendable~public~16,45
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,42
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,12
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<B>?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: B, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~13,5,99
	C~~B~Instantiable, @unchecked Sendable~public~24,225
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,235,236
	C~~A~Instantiable~public~4,2,28
	C~~Mid~Instantiable~public~16,31,73
	S~@Instantiable^public final class A: Instantiable {^    public init(second: Second, leaf: LazilyInstantiated<Leaf>?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Leaf?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~~A~Instantiable~public~21,5
	C~~Second~Instantiable~public~80
	S~@Instantiable^public final class A: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, b: B) {^        self.b = b^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(other: A, aBuilder: Instantiator<A>, leaf: LeafP) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf: LeafP^}
	C~~A~Instantiable~public~21,80
	C~~Mid~Instantiable~public~74,16,31
	S~@Instantiable^public final class A: Instantiable {^    public init(renamed: LeafP?, b: B) {^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(b: LazilyInstantiated<B>, a: LazilyInstantiated<A>, leaf: LeafP) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: LeafP^}
	C~~B~Instantiable, @unchecked Sendable~public~23,9
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,229
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,131
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,35
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<B>?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self, onlyIfAvailable: true) public let renamed: Instantiator<B>?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable~public~21,18
	C~~Reader~Instantiable~public~76
	C~~Second~Instantiable~public~99
	C~isRoot: true~Root~Instantiable~public~74,19
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable {^    public init(reader: Reader, b: B) {^        self.b = b^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let b: B^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: LeafP) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LeafP^}
	C~~A~Instantiable, @unchecked Sendable~public~21,5,28
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, b: B) {^        self.b = b^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: B^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~0
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,42
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<B>?, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<B>?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~0,10,37
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~23,79
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (any LeafP)?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable~public~0,37
	C~~Mid~Instantiable~public~24,21,80
	S~@Instantiable^public final class B: Instantiable {^    public init(leaf: Instantiator<Leaf>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(renamed: LeafP?, b: B, a: A) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~B~Instantiable, @unchecked Sendable~public~23,99
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~Second~Instantiable, @unchecked Sendable~public~20
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,30
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,28
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(reader: Reader, a: A) {^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(second: Second, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~66,3
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: Leaf) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~3,117
	C~~Mid~Instantiable, @unchecked Sendable~public~23,103
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>, mid: Mid) {^        self.mid = mid^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<B>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable~public~131,19
	C~~Mid~Instantiable~public~0,10,35
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: Instantiator<B>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(renamed: Instantiator<B>?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self, onlyIfAvailable: true) public let renamed: Instantiator<B>?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~16,31,14
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~24
	C~~B~Instantiable, @unchecked Sendable~public~23,2
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,36
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<Leaf>?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<Leaf>?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~24,45
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: SendableLazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf: Leaf) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LeafP, leaf0: LeafP, a: A) {^        self.a = a^        self.leaf0 = leaf0^        self.leaf = leaf^    }^^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: LeafP.self) public let leaf: LeafP^    @Instantiated public let leaf0: LeafP^    @Instantiated public let a: A^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~13,99
	C~~Mid~Instantiable, @unchecked Sendable~public~0,79
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: (any LeafP)?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any LeafP)?^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Reader~Instantiable~public~99
	C~~Mid~Instantiable~public~24,21,9
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: A?, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~21,37
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let b: B^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~24,18
	C~~Mid~Instantiable, @unchecked Sendable~public~15,16
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(reader: Reader, a: A) {^        self.a = a^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: LazilyInstantiated<A>, leaf: SendableLazilyInstantiated<B>) {^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let a: LazilyInstantiated<A>^    @Instantiated public let leaf: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<A>?, b: B) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<A>?, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<A>?^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~66,19
	C~~Mid~Instantiable, @unchecked Sendable~public~24,21,45
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: Instantiator<Leaf>?, b: LazilyInstantiated<B>) {^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<Leaf>?^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(midBuilder: Instantiator<Mid>, leaf: Leaf) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: Leaf^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~0,35
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<B>?, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<B>.self, onlyIfAvailable: true) public let renamed: Instantiator<B>?^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17,104
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: SendableLazilyInstantiated<B>?, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableLazilyInstantiated<B>?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~~Mid~Instantiable~public~24,17,45
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Leaf?, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~isRoot: true~Root~Instantiable~public~11,3
	C~~Mid~Instantiable~public~24,99
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(mid: Mid, leaf: Instantiator<A>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Instantiator<A>?, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<A>?^    @Instantiated public let a: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~24,21,80
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: LeafP?, b: B, a: A) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: LeafP.self, onlyIfAvailable: true) public let renamed: LeafP?^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~0,4,45
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: Leaf?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~isRoot: true~Root~Instantiable~public~19,117
	C~~Mid~Instantiable~public~24,17,34
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: LazilyInstantiated<B>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: B?, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable {^    public init(second: Second, leaf: LazilyInstantiated<A>?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<A>?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: A, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Forwarded public let leaf: A^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~24,34,7
	C~~Mid~Instantiable, @unchecked Sendable~public~24,117
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(secondBuilder: Instantiator<Second>, leaf: B?, a: A) {^        self.a = a^        self.leaf = leaf^        self.secondBuilder = secondBuilder^    }^^    @Instantiated public let secondBuilder: Instantiator<Second>^    @Received(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<B>, a: A) {^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<B>^    @Instantiated public let a: A^}
	C~~B~Instantiable, @unchecked Sendable~public~0,9
	C~~Mid~Instantiable, @unchecked Sendable~public~23,13,225
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: B, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: B, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: B^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~238,3
	C~~Mid~Instantiable, @unchecked Sendable~public~236,24,21
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf0: LazilyInstantiated<A>) {^        self.leaf0 = leaf0^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf0: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: B, a: A, leaf: A) {^        self.leaf = leaf^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: A.self) public let leaf: A^}
	C~~Mid~Instantiable, @unchecked Sendable~public~236,239,23,13
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf0: A, leaf: A) {^        self.leaf = leaf^        self.leaf0 = leaf0^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf0: A^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: A.self) public let leaf: A^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~19,228
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,237
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(leaf: B?, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated(onlyIfAvailable: true) public let leaf: B?^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: B?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B?.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~31,5,28
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~74,23,13
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, b: LazilyInstantiated<B>) {^        self.b = b^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let b: LazilyInstantiated<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf: LeafP) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: LeafP^}
	C~fulfillingAdditionalTypes: [LeafP.self]~B~LeafP, Instantiable, @unchecked Sendable~public~23,27
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class B: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<any LeafP>?, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~~B~Instantiable, @unchecked Sendable~public~23,18,14
	C~~Mid~Instantiable, @unchecked Sendable~public~24,17
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(renamed: B?, reader: Reader, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable, @unchecked Sendable~public~13,9
	C~~B~Instantiable, @unchecked Sendable~public~23,79
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class A: LeafP, Instantiable, @unchecked Sendable {^    public init(leaf: A?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: A?^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	C~fulfillingAdditionalTypes: [LeafP.self]~A~LeafP, Instantiable~public~21
	C~isRoot: true~Root~Instantiable~public~19,6
	C~~Mid~Instantiable~public~0,10,8
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(leaf: LazilyInstantiated<A>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: LazilyInstantiated<A>?, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<A>?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~~A~Instantiable, @unchecked Sendable~public~4,2
	C~~Mid~Instantiable, @unchecked Sendable~public~23,10,20
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>?, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(mid: Mid, leaf: Instantiator<Leaf>) {^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: Instantiator<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(renamed: Instantiator<Leaf>?, other: A, aBuilder: SendableInstantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true) public let renamed: Instantiator<Leaf>?^    @Instantiated public let other: A^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	C~isRoot: true~Root~Instantiable~public~117,19
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<B>) {^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<B>^}
	C~~Mid~Instantiable~public~16,31,20
	S~@Instantiable^public final class Mid: Instantiable {^    public init(renamed: Instantiator<Leaf>?, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>) {^        self.a = a^        self.b = b^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true) public let renamed: Instantiator<Leaf>?^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), second: Second, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), a: A) {^        self.stamp = stamp^        self.a = a^    }^^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LazilyInstantiated<any LeafP>?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>, leaf: SendableLazilyInstantiated<Leaf>) {^        self.stamp = stamp^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: Leaf?, a: A) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let renamed: Leaf?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(twin: ErasedInstantiator<(), AnyLeaf>, anyBBuilder: ErasedInstantiator<(), AnyB>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.twin = twin^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let twin: ErasedInstantiator<(), AnyLeaf>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyCBuilder: ErasedInstantiator<(), AnyC>, anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<any LeafP>?, twin: ErasedInstantiator<(), AnyLeaf>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.twin = twin^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<any LeafP>?^    @Received public let twin: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(leaf: ErasedInstantiator<(), AnyLeaf>, mid: Mid, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, otherBuilder: Instantiator<A>, leaf: ErasedInstantiator<(), AnyLeaf>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let otherBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let leaf: ErasedInstantiator<(), AnyLeaf>?^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(screenBuilder: Instantiator<Screen>, cell: Cell, row: Row) {^        self.row = row^        self.cell = cell^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let cell: Cell^    @Instantiated public let row: Row^}
	S~@Instantiable^public final class Panel: Instantiable, @unchecked Sendable {^    init(need: any Need, leaf: SendableLazilyInstantiated<Leaf>) {^        self.leaf = leaf^        self.need = need^    }^^    @Instantiated public let need: any Need^    @Forwarded public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need.self])^public final class Provider: Instantiable, Need, @unchecked Sendable {^    public init(cell: Cell, leaf: LazilyInstantiated<Leaf>?) {^        self.leaf = leaf^        self.cell = cell^    }^^    @Instantiated public let cell: Cell^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^}
	C~generateMock: .public~A~Instantiable~public~4,57,18,48
	C~generateMock: .public~B~Instantiable~public~24
	C~generateMock: .public~C~Instantiable~public~24
	C~generateMock: .public~Reader~Instantiable~public~240
	C~generateMock: .public~Deep~Instantiable~public~50
	C~generateMock: .public~Root~Instantiable~public~3
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, reader: Reader, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Root: Instantiable {^    public init(second: Second, leaf: LazilyInstantiated<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.leaf = leaf^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let leaf: LazilyInstantiated<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	C~fulfillingAdditionalTypes: [LeafP.self], generateMock: .public~A~LeafP, Instantiable~public~64,4,57
	C~~B~Instantiable~public~225,24,7
	C~~Mid~Instantiable~public~46,18
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, leaf: SendableLazilyInstantiated<Leaf>, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, twin: LazilyInstantiated<Leaf>, a: A) {^        self.a = a^        self.twin = twin^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Received public let twin: LazilyInstantiated<Leaf>^    @Instantiated public let a: A^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(twin: LazilyInstantiated<Leaf>, midBuilder: Instantiator<Mid>) {^        self.midBuilder = midBuilder^        self.twin = twin^    }^^    @Instantiated public let twin: LazilyInstantiated<Leaf>^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: LazilyInstantiated<Leaf>, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	C~~A~Instantiable, @unchecked Sendable~public~40,41
	C~~B~Instantiable, @unchecked Sendable~public~0,33,50
	C~~C~Instantiable, @unchecked Sendable~public~0,60
	C~~Mid~Instantiable, @unchecked Sendable~public~43,18
	C~generateMock: .public~A~Instantiable~public~120,119,40,18
	C~~B~Instantiable~public~225,41,46,121,50
	C~~Root~Instantiable~public~16,17
	C~generateMock: .public~A~Instantiable, @unchecked Sendable~public~4,57,48
	C~~C~Instantiable, @unchecked Sendable~public~0,241
	C~~Root~Instantiable, @unchecked Sendable~public~3,61
	C~~Mid~Instantiable, @unchecked Sendable~public~43,17,18
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public init(deep: Deep, twin: ErasedInstantiator<(), AnyA>, leaf: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.twin = twin^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let twin: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(twin: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, leaf: ErasedInstantiator<(), AnyA>, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.twin = twin^    }^^    @Received public let twin: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: ErasedInstantiator<(), AnyA>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, a: LazilyInstantiated<A>) {^        self.a = a^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(deep: Deep, renamed: any LeafP, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (any LeafP).self) public let renamed: any LeafP^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(a: A, leaf: any LeafP) {^        self.leaf = leaf^        self.a = a^    }^^    @Instantiated public let a: A^    @Instantiated public let leaf: any LeafP^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: any LeafP) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: any LeafP^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(engine: Engine, leaf: Leaf, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: Leaf.self) public let leaf: Leaf^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Root: Instantiable {^    public init(reader: Reader, leaf0: Leaf, otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf0 = leaf0^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let leaf0: Leaf^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(deep: Deep, renamed: ErasedInstantiator<(), AnyB>?, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Received(fulfilledByDependencyNamed: "anyBBuilder", ofType: (ErasedInstantiator<(), AnyB>).self, onlyIfAvailable: true) public let renamed: ErasedInstantiator<(), AnyB>?^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^}
	C~generateMock: .public~A~Instantiable~public~21,75
	C~~B~Instantiable~public~11,0,28,50
	C~~Mid~Instantiable~public~64,0,18
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, b: LazilyInstantiated<B>, leaf: @escaping @Sendable () -> Void) {^        self.leaf = leaf^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: LazilyInstantiated<B>^    @Forwarded public let leaf: @Sendable () -> Void^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(engine: Engine, aBuilder: Instantiator<A>, c: LazilyInstantiated<C>) {^        self.c = c^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(second: Second, readerBuilder: Instantiator<Reader>, anyABuilder: SendableErasedInstantiator<@Sendable () -> Void, AnyA>) {^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<@Sendable () -> Void, AnyA>^}
	C~generateMock: .public~A~Instantiable~public~66,21,75,5
	C~~B~Instantiable~public~0,82
	C~~C~Instantiable~public~66,0
	C~~Root~Instantiable~public~81,0,10
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(engine: Engine, second: Second, leaf: Instantiator<B>?, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let second: Second^    @Received(onlyIfAvailable: true) public let leaf: Instantiator<B>?^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafAlias.self])^public final class B: LeafP, Instantiable {^    public init(engine: Engine, leaf: Instantiator<B>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let leaf: Instantiator<B>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: LeafAlias, b: B, a: A) {^        self.a = a^        self.b = b^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LeafAlias^    @Instantiated public let b: B^    @Instantiated public let a: A^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyCBuilder: ErasedInstantiator<(), AnyC>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(a: A, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.engine = engine^    }^^    @Instantiated public let a: A^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(a: A, renamed: B?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.renamed = renamed^    }^^    @Instantiated public let a: A^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^}
	S~@Instantiable^public final class Second: Instantiable {^    public let stamp: Stamp^    public init(leaf: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received public let leaf: B^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: B^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, otherBuilder: Instantiator<A>, second: Second, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.otherBuilder = otherBuilder^        self.second = second^    }^^    @Instantiated public let a: A^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let second: Second^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, reader: Reader, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), twin: (any AbsentP)?, a: A) {^        self.stamp = stamp^        self.a = a^        self.twin = twin^    }^^    @Received public let twin: (any AbsentP)?^    @Instantiated public let a: A^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: (any AbsentP)?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: (any AbsentP)?^}
	S~@Instantiable^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>, leaf: (any AbsentP)?, twin: (any AbsentP)?) {^        self.stamp = stamp^        self.twin = twin^        self.leaf = leaf^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated(onlyIfAvailable: true) public let leaf: (any AbsentP)?^    @Instantiated(onlyIfAvailable: true) public let twin: (any AbsentP)?^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Leaf?, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Leaf: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), token: Token) {^        self.stamp = stamp^        self.token = token^    }^^    @Received public let token: Token^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), deep: Deep, readerBuilder: Instantiator<Reader>, leaf: LazilyInstantiated<Leaf>, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>, token: Token) {^        self.stamp = stamp^        self.token = token^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LazilyInstantiated<Leaf>, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Leaf?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: B, a: A, token: Token) {^        self.stamp = stamp^        self.token = token^        self.a = a^        self.b = b^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^    @Instantiated public let token: Token^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, leaf: ErasedInstantiator<(), AnyA>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.deep = deep^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, leaf: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(renamed: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyA>).self) public let renamed: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), deep: Deep, leaf: ErasedInstantiator<(), AnyA>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.leaf = leaf^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, leaf: ErasedInstantiator<(), AnyA>, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyA>).self) public let renamed: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), mid: Mid) {^        self.stamp = stamp^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: ErasedInstantiator<(), AnyA>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable(fulfillingAdditionalTypes: [LeafP.self])^public final class Leaf: LeafP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(aBuilder: Instantiator<A>, token: Token?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.token = token^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Received(onlyIfAvailable: true) public let token: Token?^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, anyABuilder: ErasedInstantiator<(), AnyA>, reader: Reader, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let token: Token^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let reader: Reader^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(token: Token, midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.token = token^        self.midBuilder = midBuilder^    }^^    @Instantiated public let token: Token^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: any LeafP, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated public let leaf: any LeafP^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public let stamp: Stamp^    public init(bBuilder: Instantiator<B>, leaf: ErasedInstantiator<(), AnyLeaf>, twin: ErasedInstantiator<(), AnyLeaf>, deep: Deep, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.twin = twin^        self.deep = deep^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let twin: ErasedInstantiator<(), AnyLeaf>^    @Instantiated public let deep: Deep^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(cBuilder: Instantiator<C>, anyABuilder: ErasedInstantiator<(), AnyA>, readerBuilder: Instantiator<Reader>, renamed: ErasedInstantiator<(), AnyLeaf>, twin: ErasedInstantiator<(), AnyLeaf>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.renamed = renamed^        self.twin = twin^    }^^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self) public let renamed: ErasedInstantiator<(), AnyLeaf>^    @Received public let twin: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable {^    public let stamp: Stamp^    public init(renamed: ErasedInstantiator<(), AnyLeaf>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.renamed = renamed^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: (ErasedInstantiator<(), AnyLeaf>).self) public let renamed: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: ErasedInstantiator<(), AnyLeaf>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "Leaf", erasedToConcreteExistential: true) public let leaf: ErasedInstantiator<(), AnyLeaf>^}
	S~@Instantiable^public final class Leaf: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: Leaf?, c: C, b: B) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: Leaf?^    @Instantiated public let c: C^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: LazilyInstantiated<Leaf>?) {^        self.stamp = stamp^        self.leaf = leaf^    }^^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<Leaf>?^}
	S~@Instantiable^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), mid: Mid, leaf: SendableLazilyInstantiated<Leaf>) {^        self.stamp = stamp^        self.leaf = leaf^        self.mid = mid^    }^^    @Instantiated public let mid: Mid^    @Instantiated public let leaf: SendableLazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf: LazilyInstantiated<Leaf>) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let leaf: LazilyInstantiated<Leaf>^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(b: B, engine: Engine, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let b: B^    @Instantiated public let engine: Engine^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(c: C, anyABuilder: ErasedInstantiator<(), AnyA>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.c = c^        self.anyABuilder = anyABuilder^    }^^    @Instantiated public let c: C^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class C: Instantiable {^    public let stamp: Stamp^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: LazilyInstantiated<B>?, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<B>?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public let stamp: Stamp^    public init(midBuilder: Instantiator<Mid>, leaf: LazilyInstantiated<B>, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.midBuilder = midBuilder^        self.leaf = leaf^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let leaf: LazilyInstantiated<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(a: A, leaf: B, stamp: Stamp = Stamp()) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^    }^^    @Instantiated public let a: A^    @Received public let leaf: B^}
	C~generateMock: .public~A~Instantiable~public~4,30,242,50
	C~generateMock: .public~B~Instantiable~public~53,46,243,50
	C~generateMock: .public~Root~Instantiable~public~53,19
	C~generateMock: .public~Mid~Instantiable~public~16,31,124,18
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(engine: Engine, second: Second, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.second = second^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let second: Second^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, readerBuilder: Instantiator<Reader>, anyABuilder: ErasedInstantiator<(), AnyA>, token: Token) {^        self.token = token^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class Root: Instantiable {^    public init(midBuilder: Instantiator<Mid>, token: Token) {^        self.token = token^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^    @Instantiated public let token: Token^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(leaf: Leaf, otherBuilder: Instantiator<A>, a: A) {^        self.a = a^        self.otherBuilder = otherBuilder^        self.leaf = leaf^    }^^    @Instantiated public let leaf: Leaf^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^}
	S~@Instantiable(generateMock: .public)^public final class A: Instantiable {^    public init(deep: Deep, renamed: B?, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^        self.renamed = renamed^        self.deep = deep^    }^^    @Instantiated public let deep: Deep^    @Received(fulfilledByDependencyNamed: "leaf", ofType: B.self, onlyIfAvailable: true) public let renamed: B?^    @Instantiated public let cBuilder: Instantiator<C>^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(other: A, aBuilder: Instantiator<A>, leaf0: LazilyInstantiated<B>, leaf: B) {^        self.leaf = leaf^        self.leaf0 = leaf0^        self.aBuilder = aBuilder^        self.other = other^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let leaf0: LazilyInstantiated<B>^    @Received(fulfilledByDependencyNamed: "leaf0", ofType: B.self) public let leaf: B^}
	C~~Mid~Instantiable~public~46,5
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, leaf: Leaf, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.leaf = leaf^        self.row = row^    }^^    @Instantiated public let row: Row^    @Instantiated public let leaf: Leaf^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateDependencyTree: true~OtherScreen~Instantiable, @unchecked Sendable~~142
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screen: Screen, otherPanelBuilder: Instantiator<OtherPanel>) {^        self.otherPanelBuilder = otherPanelBuilder^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let otherPanelBuilder: Instantiator<OtherPanel>^}
	S~@Instantiable(fulfillingAdditionalTypes: [Need0.self])^public final class Provider0: Instantiable, Need0, @unchecked Sendable {^    public init(mark: Mark?, secondScreenBuilder: Instantiator<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenBuilder = secondScreenBuilder^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreenBuilder: Instantiator<Screen>^    @Instantiated public let screen: Screen^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screenBuilder: SendableInstantiator<Screen>, mark: Mark) {^        self.mark = mark^        self.screenBuilder = screenBuilder^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true, generateMock: .public)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, need0Lazy: LazilyInstantiated<any Need0>, panel: Panel) {^        self.panel = panel^        self.need0Lazy = need0Lazy^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let panel: Panel^}
	S~@Instantiable(generateDependencyTree: true, generateMock: .public)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(need0Lazy: LazilyInstantiated<any Need0>, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need0Lazy = need0Lazy^    }^^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let otherPanel: OtherPanel^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(secondScreenLazy: LazilyInstantiated<Screen>, screenLazy: LazilyInstantiated<Screen>, word: Note) {^        self.word = word^        self.screenLazy = screenLazy^        self.secondScreenLazy = secondScreenLazy^    }^^    @Instantiated public let secondScreenLazy: LazilyInstantiated<Screen>^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^    @Forwarded public let word: Note^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~244
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondScreenBuilder: Instantiator<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenBuilder = secondScreenBuilder^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreenBuilder: Instantiator<Screen>^    @Instantiated public let screen: Screen^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(thirdScreenBuilder: Instantiator<ThirdScreen>, screenOnceMoreBuilder: Instantiator<Screen>, screenLazy: SendableLazilyInstantiated<Screen>, mark: Mark) {^        self.mark = mark^        self.screenLazy = screenLazy^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^        self.thirdScreenBuilder = thirdScreenBuilder^    }^^    @Instantiated public let thirdScreenBuilder: Instantiator<ThirdScreen>^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(row: Row, screenAgainBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.screenAgainBuilder = screenAgainBuilder^        self.row = row^    }^^    @Instantiated public let row: Row^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(secondScreenLazy: LazilyInstantiated<Screen>, screen: Screen) {^        self.screen = screen^        self.secondScreenLazy = secondScreenLazy^    }^^    @Instantiated public let secondScreenLazy: LazilyInstantiated<Screen>^    @Instantiated public let screen: Screen^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(thirdScreenBuilder: Instantiator<ThirdScreen>, screenBuilder: SendableInstantiator<Screen>) {^        self.screenBuilder = screenBuilder^        self.thirdScreenBuilder = thirdScreenBuilder^    }^^    @Instantiated public let thirdScreenBuilder: Instantiator<ThirdScreen>^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable, @unchecked Sendable {^    init(screenAgainBuilder: Instantiator<Screen>, need0Lazy: LazilyInstantiated<any Need0>, panel: Panel) {^        self.panel = panel^        self.need0Lazy = need0Lazy^        self.screenAgainBuilder = screenAgainBuilder^    }^^    @Instantiated public let screenAgainBuilder: Instantiator<Screen>^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let panel: Panel^}
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: SendableInstantiator<Screen>, need0Lazy: LazilyInstantiated<any Need0>, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need0Lazy = need0Lazy^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let need0Lazy: LazilyInstantiated<any Need0>^    @Instantiated public let otherPanel: OtherPanel^}
	S~@Instantiable^public final class Holder0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, secondScreen: Screen, screen: Screen) {^        self.screen = screen^        self.secondScreen = secondScreen^        self.mark = mark^    }^^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let secondScreen: Screen^    @Instantiated public let screen: Screen^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(screen: Screen, mark: Mark) {^        self.mark = mark^        self.screen = screen^    }^^    @Instantiated public let screen: Screen^    @Instantiated public let mark: Mark^}
	C~fulfillingAdditionalTypes: [Need0.self]~Provider0~Instantiable, Need0, @unchecked Sendable~public~245
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screenBuilder: SendableInstantiator<Screen>) {^        self.screenBuilder = screenBuilder^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(otherScreen: OtherScreen, screenLazy: SendableLazilyInstantiated<Screen>) {^        self.screenLazy = screenLazy^        self.otherScreen = otherScreen^    }^^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~246
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~247
	C~~X2~Instantiable, @unchecked Sendable~public~248
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~249
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s0Other: S0, s2Other: S2) { self.s2Other = s2Other; self.s0Other = s0Other }^    @Instantiated public let s0Other: S0^    @Instantiated public let s2Other: S2^}
	R~public protocol P3: Sendable {}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s3OtherBuilder: Instantiator<S3>, p0: any P0) { self.p0 = p0; self.s3OtherBuilder = s3OtherBuilder }^    @Instantiated public let s3OtherBuilder: Instantiator<S3>^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s1OtherBuilder: Instantiator<S1>, p1: any P1) { self.p1 = p1; self.s1OtherBuilder = s1OtherBuilder }^    @Instantiated public let s1OtherBuilder: Instantiator<S1>^    @Instantiated public let p1: any P1^}
	S~@Instantiable(generateDependencyTree: true)^public final class S3: Instantiable, @unchecked Sendable {^    init(s2Other: S2, p3: any P3, p0: any P0) { self.p0 = p0; self.p3 = p3; self.s2Other = s2Other }^    @Instantiated public let s2Other: S2^    @Instantiated public let p3: any P3^    @Instantiated public let p0: any P0^}
	S~@Instantiable(fulfillingAdditionalTypes: [P0.self])^public final class F0: Instantiable, P0, @unchecked Sendable {^    public init(s0Builder: Instantiator<S0>, s3Other: S3) { self.s3Other = s3Other; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let s3Other: S3^}
	C~~X1~Instantiable, @unchecked Sendable~public~250
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~251
	S~@Instantiable(fulfillingAdditionalTypes: [P3.self])^public final class F3: Instantiable, P3, @unchecked Sendable {^    public init(s3Lazy: LazilyInstantiated<S3>, s3Builder: Instantiator<S3>) { self.s3Builder = s3Builder; self.s3Lazy = s3Lazy }^    @Instantiated public let s3Lazy: LazilyInstantiated<S3>^    @Instantiated public let s3Builder: Instantiator<S3>^}
	C~isRoot: true~Home~Instantiable, @unchecked Sendable~public~252
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(p2: any P2, p1: any P1) { self.p1 = p1; self.p2 = p2 }^    @Instantiated public let p2: any P2^    @Instantiated public let p1: any P1^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~250
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~253
	S~@Instantiable^public final class X2: Instantiable, @unchecked Sendable {^    public init(s2OtherBuilder: Instantiator<S2>, s0Lazy: LazilyInstantiated<S0>) { self.s0Lazy = s0Lazy; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let s2OtherBuilder: Instantiator<S2>^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s2Builder: Instantiator<S2>, s0Lazy: LazilyInstantiated<S0>) { self.s0Lazy = s0Lazy; self.s2Builder = s2Builder }^    @Instantiated public let s2Builder: Instantiator<S2>^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s3Lazy: LazilyInstantiated<S3>, p0: any P0) { self.p0 = p0; self.s3Lazy = s3Lazy }^    @Instantiated public let s3Lazy: LazilyInstantiated<S3>^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s0OtherLazy: LazilyInstantiated<S0>, p1: any P1) { self.p1 = p1; self.s0OtherLazy = s0OtherLazy }^    @Instantiated public let s0OtherLazy: LazilyInstantiated<S0>^    @Instantiated public let p1: any P1^}
	C~generateDependencyTree: true~S3~Instantiable, @unchecked Sendable~~254
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~255
	S~@Instantiable(fulfillingAdditionalTypes: [P1.self])^public final class F1: Instantiable, P1, @unchecked Sendable {^    public init(mark: Mark?, s3: S3) { self.s3 = s3; self.mark = mark }^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let s3: S3^}
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~256
	S~@Instantiable^public final class X3: Instantiable, @unchecked Sendable {^    public init(mark: Mark, s0OtherLazy: LazilyInstantiated<S0>) { self.s0OtherLazy = s0OtherLazy; self.mark = mark }^    @Received public let mark: Mark^    @Instantiated public let s0OtherLazy: LazilyInstantiated<S0>^}
	C~fulfillingAdditionalTypes: [P3.self]~F3~Instantiable, P3, @unchecked Sendable~public~257
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s3Lazy: LazilyInstantiated<S3>, mark: Mark) { self.mark = mark; self.s3Lazy = s3Lazy }^    @Instantiated public let s3Lazy: LazilyInstantiated<S3>^    @Instantiated public let mark: Mark^}
	C~~M1~Instantiable, @unchecked Sendable~~150
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s1OtherBuilder: SendableInstantiator<S1>, m1: Instantiator<M1>) { self.m1 = m1; self.s1OtherBuilder = s1OtherBuilder }^    @Instantiated public let s1OtherBuilder: SendableInstantiator<S1>^    @Instantiated public let m1: Instantiator<M1>^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~258
	C~~X1~Instantiable, @unchecked Sendable~public~259
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s0: S0, s1Lazy: LazilyInstantiated<S1>, mark: Mark) { self.mark = mark; self.s1Lazy = s1Lazy; self.s0 = s0 }^    @Instantiated public let s0: S0^    @Instantiated public let s1Lazy: LazilyInstantiated<S1>^    @Instantiated public let mark: Mark^}
	C~~X0~Instantiable, @unchecked Sendable~public~251
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~260
	S~@Instantiable(fulfillingAdditionalTypes: [P1.self])^public final class F1: Instantiable, P1, @unchecked Sendable {^    public init(s2: S2, s0Builder: Instantiator<S0>) { self.s0Builder = s0Builder; self.s2 = s2 }^    @Instantiated public let s2: S2^    @Instantiated public let s0Builder: Instantiator<S0>^}
	C~~X2~Instantiable, @unchecked Sendable~public~252
	C~isRoot: true~Home~Instantiable, @unchecked Sendable~public~251
	C~~X0~Instantiable, @unchecked Sendable~public~157
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~251
	S~@Instantiable(fulfillingAdditionalTypes: [P2.self])^public final class F2: Instantiable, P2, @unchecked Sendable {^    public init(s2OtherBuilder: Instantiator<S2>, s1Builder: SendableInstantiator<S1>) { self.s1Builder = s1Builder; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let s2OtherBuilder: Instantiator<S2>^    @Instantiated public let s1Builder: SendableInstantiator<S1>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s0Builder: Instantiator<S0>, s0Lazy: LazilyInstantiated<S0>) { self.s0Lazy = s0Lazy; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^}
	C~~M0~Instantiable, @unchecked Sendable~~149
	C~generateDependencyTree: true~S0~Instantiable, @unchecked Sendable~~261
	S~@Instantiable^public final class M1: Instantiable, @unchecked Sendable {^    init(p1: any P1, p0: any P0) { self.p0 = p0; self.p1 = p1 }^    @Instantiated public let p1: any P1^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s1Builder: Instantiator<S1>, m1: Instantiator<M1>) { self.m1 = m1; self.s1Builder = s1Builder }^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let m1: Instantiator<M1>^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~252
	C~~X1~Instantiable, @unchecked Sendable~public~262
	C~isRoot: true~Home~Instantiable, @unchecked Sendable~public~151
	S~@Instantiable(fulfillingAdditionalTypes: [P0.self])^public final class F0: Instantiable, P0, @unchecked Sendable {^    public init(s2: S2, s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder; self.s2 = s2 }^    @Instantiated public let s2: S2^    @Instantiated public let s1Builder: Instantiator<S1>^}
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~263
	S~@Instantiable(fulfillingAdditionalTypes: [P2.self])^public final class F2: Instantiable, P2, @unchecked Sendable {^    public init(s1Builder: Instantiator<S1>, s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder; self.s1Builder = s1Builder }^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let s2Builder: Instantiator<S2>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s2: S2, mark: Mark) { self.mark = mark; self.s2 = s2 }^    @Instantiated public let s2: S2^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(p2: any P2, p0: any P0) { self.p0 = p0; self.p2 = p2 }^    @Instantiated public let p2: any P2^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S2: Instantiable, @unchecked Sendable {^    init(s1Builder: SendableInstantiator<S1>, p2: any P2) { self.p2 = p2; self.s1Builder = s1Builder }^    @Instantiated public let s1Builder: SendableInstantiator<S1>^    @Instantiated public let p2: any P2^}
	S~@Instantiable(fulfillingAdditionalTypes: [P0.self])^public final class F0: Instantiable, P0, @unchecked Sendable {^    public init(mark: Mark, s0OtherBuilder: Instantiator<S0>) { self.s0OtherBuilder = s0OtherBuilder; self.mark = mark }^    @Instantiated public let mark: Mark^    @Instantiated public let s0OtherBuilder: Instantiator<S0>^}
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~250
	S~@Instantiable(fulfillingAdditionalTypes: [P2.self])^public final class F2: Instantiable, P2, @unchecked Sendable {^    public init(mark: Mark, s1Builder: SendableInstantiator<S1>, s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder; self.s1Builder = s1Builder; self.mark = mark }^    @Instantiated public let mark: Mark^    @Instantiated public let s1Builder: SendableInstantiator<S1>^    @Instantiated public let s2Builder: Instantiator<S2>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s1OtherLazy: LazilyInstantiated<S1>, mark: Mark) { self.mark = mark; self.s1OtherLazy = s1OtherLazy }^    @Instantiated public let s1OtherLazy: LazilyInstantiated<S1>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s0Builder: Instantiator<S0>, p0: any P0) { self.p0 = p0; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s2Builder: SendableInstantiator<S2>, p2: any P2, p1: any P1) { self.p1 = p1; self.p2 = p2; self.s2Builder = s2Builder }^    @Instantiated public let s2Builder: SendableInstantiator<S2>^    @Instantiated public let p2: any P2^    @Instantiated public let p1: any P1^}
	S~@Instantiable(fulfillingAdditionalTypes: [P0.self])^public final class F0: Instantiable, P0, @unchecked Sendable {^    public init(s2Builder: Instantiator<S2>, s1Builder: SendableInstantiator<S1>) { self.s1Builder = s1Builder; self.s2Builder = s2Builder }^    @Instantiated public let s2Builder: Instantiator<S2>^    @Instantiated public let s1Builder: SendableInstantiator<S1>^}
	C~~X2~Instantiable, @unchecked Sendable~public~151
	C~isRoot: true~Home~Instantiable, @unchecked Sendable~public~256
	S~@Instantiable(generateDependencyTree: true)^public final class S3: Instantiable, @unchecked Sendable {^    init(s3OtherBuilder: SendableInstantiator<S3>, p3: any P3, p0: any P0) { self.p0 = p0; self.p3 = p3; self.s3OtherBuilder = s3OtherBuilder }^    @Instantiated public let s3OtherBuilder: SendableInstantiator<S3>^    @Instantiated public let p3: any P3^    @Instantiated public let p0: any P0^}
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init(s1: S1, s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder; self.s1 = s1 }^    @Instantiated public let s1: S1^    @Instantiated public let s2Builder: Instantiator<S2>^}
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~264
	S~@Instantiable^public final class X2: Instantiable, @unchecked Sendable {^    public init(mark: Mark, s3Builder: Instantiator<S3>) { self.s3Builder = s3Builder; self.mark = mark }^    @Received public let mark: Mark^    @Instantiated public let s3Builder: Instantiator<S3>^}
	S~@Instantiable(fulfillingAdditionalTypes: [P3.self])^public final class F3: Instantiable, P3, @unchecked Sendable {^    public init(mark: Mark?, s3Builder: Instantiator<S3>) { self.s3Builder = s3Builder; self.mark = mark }^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let s3Builder: Instantiator<S3>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s1Builder: Instantiator<S1>, s2OtherLazy: LazilyInstantiated<S2>, mark: Mark) { self.mark = mark; self.s2OtherLazy = s2OtherLazy; self.s1Builder = s1Builder }^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let s2OtherLazy: LazilyInstantiated<S2>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s2Lazy: LazilyInstantiated<S2>, p0: any P0) { self.p0 = p0; self.s2Lazy = s2Lazy }^    @Instantiated public let s2Lazy: LazilyInstantiated<S2>^    @Instantiated public let p0: any P0^}
	S~@Instantiable(fulfillingAdditionalTypes: [P0.self])^public final class F0: Instantiable, P0, @unchecked Sendable {^    public init(s1: S1, s2Other: S2) { self.s2Other = s2Other; self.s1 = s1 }^    @Instantiated public let s1: S1^    @Instantiated public let s2Other: S2^}
	S~@Instantiable^public final class X1: Instantiable, @unchecked Sendable {^    public init(mark: Mark, s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder; self.mark = mark }^    @Instantiated public let mark: Mark^    @Instantiated public let s2Builder: Instantiator<S2>^}
	C~~X2~Instantiable, @unchecked Sendable~public~265
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s1Builder: Instantiator<S1>, s2: S2, mark: Mark) { self.mark = mark; self.s2 = s2; self.s1Builder = s1Builder }^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let s2: S2^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s0Builder: SendableInstantiator<S0>, p0: any P0) { self.p0 = p0; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: SendableInstantiator<S0>^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s0Lazy: LazilyInstantiated<S0>, p1: any P1) { self.p1 = p1; self.s0Lazy = s0Lazy }^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^    @Instantiated public let p1: any P1^}
	S~@Instantiable(generateDependencyTree: true)^public final class S2: Instantiable, @unchecked Sendable {^    init(p2: any P2, p1: any P1) { self.p1 = p1; self.p2 = p2 }^    @Instantiated public let p2: any P2^    @Instantiated public let p1: any P1^}
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init(s1: S1, s2Builder: SendableInstantiator<S2>) { self.s2Builder = s2Builder; self.s1 = s1 }^    @Instantiated public let s1: S1^    @Instantiated public let s2Builder: SendableInstantiator<S2>^}
	C~~X2~Instantiable, @unchecked Sendable~public~263
	S~@Instantiable^public final class X3: Instantiable, @unchecked Sendable {^    public init(mark: Mark, s1: S1) { self.s1 = s1; self.mark = mark }^    @Instantiated public let mark: Mark^    @Instantiated public let s1: S1^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s1Other: S1, mark: Mark) { self.mark = mark; self.s1Other = s1Other }^    @Instantiated public let s1Other: S1^    @Instantiated public let mark: Mark^}
	C~generateDependencyTree: true~S0~Instantiable, @unchecked Sendable~~266
	C~generateDependencyTree: true~S1~Instantiable, @unchecked Sendable~~267
	C~~M2~Instantiable, @unchecked Sendable~~156
	C~generateDependencyTree: true~S2~Instantiable, @unchecked Sendable~~268
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init(mark: Mark?, s3Lazy: LazilyInstantiated<S3>) { self.s3Lazy = s3Lazy; self.mark = mark }^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let s3Lazy: LazilyInstantiated<S3>^}
	S~@Instantiable(fulfillingAdditionalTypes: [P1.self])^public final class F1: Instantiable, P1, @unchecked Sendable {^    public init(s2OtherBuilder: Instantiator<S2>, s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let s2OtherBuilder: Instantiator<S2>^    @Instantiated public let s2Builder: Instantiator<S2>^}
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~263
	S~@Instantiable^public final class X3: Instantiable, @unchecked Sendable {^    public init(mark: Mark, s0: S0, s1Lazy: LazilyInstantiated<S1>) { self.s1Lazy = s1Lazy; self.s0 = s0; self.mark = mark }^    @Received public let mark: Mark^    @Instantiated public let s0: S0^    @Instantiated public let s1Lazy: LazilyInstantiated<S1>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s3Builder: SendableInstantiator<S3>, mark: Mark) { self.mark = mark; self.s3Builder = s3Builder }^    @Instantiated public let s3Builder: SendableInstantiator<S3>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(s2OtherBuilder: Instantiator<S2>, p0: any P0) { self.p0 = p0; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let s2OtherBuilder: Instantiator<S2>^    @Instantiated public let p0: any P0^}
	C~generateDependencyTree: true~S2~Instantiable, @unchecked Sendable~~269
	C~~X0~Instantiable, @unchecked Sendable~public~270
	S~@Instantiable(fulfillingAdditionalTypes: [P1.self])^public final class F1: Instantiable, P1, @unchecked Sendable {^    public init(s1: S1, s1Builder: SendableInstantiator<S1>) { self.s1Builder = s1Builder; self.s1 = s1 }^    @Instantiated public let s1: S1^    @Instantiated public let s1Builder: SendableInstantiator<S1>^}
	S~@Instantiable^public final class X2: Instantiable, @unchecked Sendable {^    public init(mark: Mark, s0Lazy: LazilyInstantiated<S0>) { self.s0Lazy = s0Lazy; self.mark = mark }^    @Received public let mark: Mark^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^}
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s2Builder: SendableInstantiator<S2>, mark: Mark) { self.mark = mark; self.s2Builder = s2Builder }^    @Instantiated public let s2Builder: SendableInstantiator<S2>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S0: Instantiable, @unchecked Sendable {^    init(p3: any P3, p0: any P0) { self.p0 = p0; self.p3 = p3 }^    @Instantiated public let p3: any P3^    @Instantiated public let p0: any P0^}
	S~@Instantiable(generateDependencyTree: true)^public final class S2: Instantiable, @unchecked Sendable {^    init(s3Builder: SendableInstantiator<S3>, p3: any P3, p2: any P2) { self.p2 = p2; self.p3 = p3; self.s3Builder = s3Builder }^    @Instantiated public let s3Builder: SendableInstantiator<S3>^    @Instantiated public let p3: any P3^    @Instantiated public let p2: any P2^}
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init(s3Builder: Instantiator<S3>, s2Builder: SendableInstantiator<S2>) { self.s2Builder = s2Builder; self.s3Builder = s3Builder }^    @Instantiated public let s3Builder: Instantiator<S3>^    @Instantiated public let s2Builder: SendableInstantiator<S2>^}
	C~~X1~Instantiable, @unchecked Sendable~public~258
	S~@Instantiable(fulfillingAdditionalTypes: [P2.self])^public final class F2: Instantiable, P2, @unchecked Sendable {^    public init(s3Builder: Instantiator<S3>, s1OtherBuilder: Instantiator<S1>) { self.s1OtherBuilder = s1OtherBuilder; self.s3Builder = s3Builder }^    @Instantiated public let s3Builder: Instantiator<S3>^    @Instantiated public let s1OtherBuilder: Instantiator<S1>^}
	C~fulfillingAdditionalTypes: [P3.self]~F3~Instantiable, P3, @unchecked Sendable~public~157
	C~isRoot: true~Home~Instantiable, @unchecked Sendable~public~264
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s0Builder: SendableInstantiator<S0>, p1: any P1) { self.p1 = p1; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: SendableInstantiator<S0>^    @Instantiated public let p1: any P1^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~271
	C~fulfillingAdditionalTypes: [P1.self]~F1~Instantiable, P1, @unchecked Sendable~public~187
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~157
	C~isRoot: true~Home~Instantiable, @unchecked Sendable~public~272
	S~@Instantiable(generateDependencyTree: true)^public final class S3: Instantiable, @unchecked Sendable {^    init(p3: any P3, p0: any P0) { self.p0 = p0; self.p3 = p3 }^    @Instantiated public let p3: any P3^    @Instantiated public let p0: any P0^}
	S~@Instantiable^public final class X0: Instantiable, @unchecked Sendable {^    public init(s3OtherBuilder: Instantiator<S3>, s0Builder: SendableInstantiator<S0>) { self.s0Builder = s0Builder; self.s3OtherBuilder = s3OtherBuilder }^    @Instantiated public let s3OtherBuilder: Instantiator<S3>^    @Instantiated public let s0Builder: SendableInstantiator<S0>^}
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~255
	S~@Instantiable(fulfillingAdditionalTypes: [P3.self])^public final class F3: Instantiable, P3, @unchecked Sendable {^    public init(mark: Mark, s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder; self.mark = mark }^    @Received public let mark: Mark^    @Instantiated public let s1Builder: Instantiator<S1>^}
	S~@Instantiable(generateDependencyTree: true)^public final class S1: Instantiable, @unchecked Sendable {^    init(s2OtherBuilder: SendableInstantiator<S2>, p1: any P1) { self.p1 = p1; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let s2OtherBuilder: SendableInstantiator<S2>^    @Instantiated public let p1: any P1^}
	S~@Instantiable(generateDependencyTree: true)^public final class S2: Instantiable, @unchecked Sendable {^    init(p2: any P2, p0: any P0) { self.p0 = p0; self.p2 = p2 }^    @Instantiated public let p2: any P2^    @Instantiated public let p0: any P0^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~251
	S~@Instantiable(fulfillingAdditionalTypes: [P1.self])^public final class F1: Instantiable, P1, @unchecked Sendable {^    public init(mark: Mark, s1Builder: SendableInstantiator<S1>, s0OtherLazy: LazilyInstantiated<S0>) { self.s0OtherLazy = s0OtherLazy; self.s1Builder = s1Builder; self.mark = mark }^    @Received public let mark: Mark^    @Instantiated public let s1Builder: SendableInstantiator<S1>^    @Instantiated public let s0OtherLazy: LazilyInstantiated<S0>^}
	C~fulfillingAdditionalTypes: [P2.self]~F2~Instantiable, P2, @unchecked Sendable~public~265
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s0Builder: Instantiator<S0>, s2Builder: Instantiator<S2>, mark: Mark) { self.mark = mark; self.s2Builder = s2Builder; self.s0Builder = s0Builder }^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let s2Builder: Instantiator<S2>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class S3: Instantiable, @unchecked Sendable {^    init(p3: any P3, p2: any P2) { self.p2 = p2; self.p3 = p3 }^    @Instantiated public let p3: any P3^    @Instantiated public let p2: any P2^}
	S~@Instantiable(fulfillingAdditionalTypes: [P2.self])^public final class F2: Instantiable, P2, @unchecked Sendable {^    public init(mark: Mark?, s1Lazy: LazilyInstantiated<S1>) { self.s1Lazy = s1Lazy; self.mark = mark }^    @Received(onlyIfAvailable: true) public let mark: Mark?^    @Instantiated public let s1Lazy: LazilyInstantiated<S1>^}
	C~fulfillingAdditionalTypes: [P3.self]~F3~Instantiable, P3, @unchecked Sendable~public~273
	S~@Instantiable(isRoot: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s3Builder: Instantiator<S3>, s2: S2, mark: Mark) { self.mark = mark; self.s2 = s2; self.s3Builder = s3Builder }^    @Instantiated public let s3Builder: Instantiator<S3>^    @Instantiated public let s2: S2^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreen: OtherScreen, screenBuilder: SendableInstantiator<Screen>, mark: Mark) {^        self.pTop = pTop^        self.mark = mark^        self.screenBuilder = screenBuilder^        self.otherScreen = otherScreen^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^    @Instantiated public let mark: Mark^}
	M~Top~Core Feature App~
	S~@Instantiable(generateDependencyTree: true)^public final class OtherScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: Instantiator<Screen>, need1Lazy: LazilyInstantiated<any Need1>, otherPanel: OtherPanel) {^        self.otherPanel = otherPanel^        self.need1Lazy = need1Lazy^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let need1Lazy: LazilyInstantiated<any Need1>^    @Instantiated public let otherPanel: OtherPanel^}
	S~@Instantiable(generateDependencyTree: true)^public final class ThirdScreen: Instantiable, @unchecked Sendable {^    init(screenBuilder: Instantiator<Screen>, need1Lazy: LazilyInstantiated<any Need1>, thirdPanel: ThirdPanel) {^        self.thirdPanel = thirdPanel^        self.need1Lazy = need1Lazy^        self.screenBuilder = screenBuilder^    }^^    @Instantiated public let screenBuilder: Instantiator<Screen>^    @Instantiated public let need1Lazy: LazilyInstantiated<any Need1>^    @Instantiated public let thirdPanel: ThirdPanel^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, thirdScreenBuilder: Instantiator<ThirdScreen>, otherScreenBuilder: Instantiator<OtherScreen>, mark: Mark) {^        self.pTop = pTop^        self.mark = mark^        self.otherScreenBuilder = otherScreenBuilder^        self.thirdScreenBuilder = thirdScreenBuilder^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let thirdScreenBuilder: Instantiator<ThirdScreen>^    @Instantiated public let otherScreenBuilder: Instantiator<OtherScreen>^    @Instantiated public let mark: Mark^}
	M~Top~Shared LibraryA LibraryB App~
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreenLazy: SendableLazilyInstantiated<OtherScreen>, mark: Mark) {^        self.pTop = pTop^        self.mark = mark^        self.otherScreenLazy = otherScreenLazy^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreenLazy: SendableLazilyInstantiated<OtherScreen>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, screenOnceMoreBuilder: Instantiator<Screen>, screen: Screen, theme: Theme) {^        self.pTop = pTop^        self.theme = theme^        self.screen = screen^        self.screenOnceMoreBuilder = screenOnceMoreBuilder^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let screenOnceMoreBuilder: Instantiator<Screen>^    @Instantiated public let screen: Screen^    @Instantiated public let theme: Theme^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreen: OtherScreen, screen: Screen) {^        self.pTop = pTop^        self.screen = screen^        self.otherScreen = otherScreen^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screen: Screen^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreen: OtherScreen, screenBuilder: Instantiator<Screen>) {^        self.pTop = pTop^        self.screenBuilder = screenBuilder^        self.otherScreen = otherScreen^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenBuilder: Instantiator<Screen>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreen: OtherScreen, screenBuilder: SendableInstantiator<Screen>) {^        self.pTop = pTop^        self.screenBuilder = screenBuilder^        self.otherScreen = otherScreen^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenBuilder: SendableInstantiator<Screen>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreen: OtherScreen, screenLazy: LazilyInstantiated<Screen>) {^        self.pTop = pTop^        self.screenLazy = screenLazy^        self.otherScreen = otherScreen^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenLazy: LazilyInstantiated<Screen>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, otherScreen: OtherScreen, screenLazy: SendableLazilyInstantiated<Screen>) {^        self.pTop = pTop^        self.screenLazy = screenLazy^        self.otherScreen = otherScreen^    }^^    @Instantiated public let pTop: any PTop^    @Instantiated public let otherScreen: OtherScreen^    @Instantiated public let screenLazy: SendableLazilyInstantiated<Screen>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, s0Builder: Instantiator<S0>, s0Lazy: LazilyInstantiated<S0>) {^        self.pTop = pTop; self.s0Lazy = s0Lazy; self.s0Builder = s0Builder }^    @Instantiated public let pTop: any PTop^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let s0Lazy: LazilyInstantiated<S0>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, s1OtherLazy: LazilyInstantiated<S1>, mark: Mark) {^        self.pTop = pTop; self.mark = mark; self.s1OtherLazy = s1OtherLazy }^    @Instantiated public let pTop: any PTop^    @Instantiated public let s1OtherLazy: LazilyInstantiated<S1>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, s1Builder: Instantiator<S1>, s2OtherLazy: LazilyInstantiated<S2>, mark: Mark) {^        self.pTop = pTop; self.mark = mark; self.s2OtherLazy = s2OtherLazy; self.s1Builder = s1Builder }^    @Instantiated public let pTop: any PTop^    @Instantiated public let s1Builder: Instantiator<S1>^    @Instantiated public let s2OtherLazy: LazilyInstantiated<S2>^    @Instantiated public let mark: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, s3Builder: Instantiator<S3>) {^        self.pTop = pTop; self.s3Builder = s3Builder }^    @Instantiated public let pTop: any PTop^    @Instantiated public let s3Builder: Instantiator<S3>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(pTop: any PTop, s0Builder: Instantiator<S0>, s2Builder: Instantiator<S2>, mark: Mark) {^        self.pTop = pTop; self.mark = mark; self.s2Builder = s2Builder; self.s0Builder = s0Builder }^    @Instantiated public let pTop: any PTop^    @Instantiated public let s0Builder: Instantiator<S0>^    @Instantiated public let s2Builder: Instantiator<S2>^    @Instantiated public let mark: Mark^}
	S~@Instantiable^public final class Drawer: Instantiable, @unchecked Sendable {^    public init(shelfBuilder: Instantiator<Shelf>, onTap: @escaping Refresh) {^        self.onTap = onTap^        self.shelfBuilder = shelfBuilder^    }^^    @Instantiated public let shelfBuilder: Instantiator<Shelf>^    @Forwarded public let onTap: Refresh^}
	S~@Instantiable^public final class Shelf: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, onRefresh: @escaping Refresh) {^        self.onRefresh = onRefresh^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Received(fulfilledByDependencyNamed: "onTap", ofType: Refresh.self) public let onRefresh: Refresh^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(drawerBuilder: Instantiator<Drawer>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.drawerBuilder = drawerBuilder^    }^^    @Instantiated public let drawerBuilder: Instantiator<Drawer>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(drawerBuilder: Instantiator<Drawer>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.drawerBuilder = drawerBuilder^    }^^    @Instantiated public let drawerBuilder: Instantiator<Drawer>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public init(drawer: Drawer, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.drawer = drawer^    }^^    @Instantiated public let drawer: Drawer^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~isRoot: true~Root~Instantiable, @unchecked Sendable~public~110,177
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(drawer: Drawer, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.drawer = drawer^    }^^    @Instantiated public let drawer: Drawer^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~110,172
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~110,177
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(drawer: Drawer, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.drawer = drawer^    }^^    @Instantiated public let drawer: Drawer^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~110,172
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~110
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~110,176
	S~@Instantiable(generateMock: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(drawerBuilder: Instantiator<Drawer>, panelBuilder: Instantiator<Panel>) {^        self.panelBuilder = panelBuilder^        self.drawerBuilder = drawerBuilder^    }^^    @Instantiated public let drawerBuilder: Instantiator<Drawer>^    @Instantiated public let panelBuilder: Instantiator<Panel>^}
	C~generateDependencyTree: true~Home~Instantiable, @unchecked Sendable~~178
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~110
	S~@Instantiable^public final class Cell: Instantiable, @unchecked Sendable {^    public init(rowBuilder: Instantiator<Row>, holder: Holder) {^        self.holder = holder^        self.rowBuilder = rowBuilder^    }^^    @Instantiated public let rowBuilder: Instantiator<Row>^    @Instantiated public let holder: Holder^}
	C~~Holder~Instantiable, @unchecked Sendable~public~160
	C~~Holder~Instantiable, @unchecked Sendable~public~162
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(leaf: SendableHandler?, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let leafMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    @Instantiated public let aBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: @escaping SendableHandler, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^    public let renamedMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), second: Second, a: LazilyInstantiated<A>) {^        self.stamp = stamp^        self.a = a^        self.second = second^    }^^    @Instantiated public let second: Second^    @Instantiated public let a: LazilyInstantiated<A>^}
	S~@Instantiable^public final class Second: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: SendableHandler?) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf?()^    }^^    @Received(onlyIfAvailable: true) public let leaf: SendableHandler?^    public let leafMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), otherBuilder: Instantiator<A>, anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: SendableLazilyInstantiated<B>) {^        self.stamp = stamp^        self.b = b^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), c: SendableLazilyInstantiated<C>) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    @Instantiated public let aBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let bBuilder: Instantiator<B>^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: any AP, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Instantiated public let a: any AP^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public init(cBuilder: SendableInstantiator<C>, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler, a: A) {^        self.a = a^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let a: A^    public let renamedMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: LazilyInstantiated<any BP>, a: LazilyInstantiated<any AP>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Instantiated public let a: LazilyInstantiated<any AP>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public init(leaf: @escaping SendableHandler, b: LazilyInstantiated<any BP>, a: LazilyInstantiated<any AP>) {^        self.a = a^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let b: LazilyInstantiated<any BP>^    @Instantiated public let a: LazilyInstantiated<any AP>^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let bBuilder: SendableInstantiator<B>^    public let renamedMade: Mark^}
	C~fulfillingAdditionalTypes: [BP.self]~B~BP, Instantiable, @unchecked Sendable~public~23
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: SendableLazilyInstantiated<any BP>, a: SendableLazilyInstantiated<any AP>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<any BP>^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, b: SendableLazilyInstantiated<B>) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    @Instantiated public let b: SendableLazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [BP.self])^public final class B: BP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, aBuilder: Instantiator<A>, c: SendableLazilyInstantiated<C>) {^        self.stamp = stamp^        self.c = c^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let c: SendableLazilyInstantiated<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: SendableHandler?) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self, onlyIfAvailable: true) public let renamed: SendableHandler?^    public let renamedMade: Mark?^}
	S~@Instantiable(generateDependencyTree: true)^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), a: SendableLazilyInstantiated<any AP>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<any AP>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable(fulfillingAdditionalTypes: [AP.self])^public final class A: AP, Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), cBuilder: SendableInstantiator<C>, bBuilder: SendableInstantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, aBuilder: SendableInstantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let aBuilder: SendableInstantiator<A>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, anyBBuilder: SendableErasedInstantiator<(), AnyB>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyBBuilder = anyBBuilder^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let engine: Engine^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Received public let leaf: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), otherBuilder: Instantiator<A>, anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.otherBuilder = otherBuilder^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<SendableHandler, AnyA>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, c: C, b: B) {^        self.stamp = stamp^        self.b = b^        self.c = c^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let c: C^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: Handler?) {^        self.stamp = stamp^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, leaf: @escaping Handler, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Forwarded public let leaf: Handler^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: Handler?) {^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(reader: Reader, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>, leaf: @escaping Handler) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, readerBuilder: Instantiator<Reader>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(b: SendableLazilyInstantiated<B>, a: SendableLazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^    }^^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, bBuilder: SendableInstantiator<B>) {^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, cBuilder: SendableInstantiator<C>) {^        self.cBuilder = cBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, a: LazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, reader: Reader, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.reader = reader^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), anyABuilder: SendableErasedInstantiator<(), AnyA>, anyCBuilder: ErasedInstantiator<(), AnyC>) {^        self.stamp = stamp^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: SendableLazilyInstantiated<B>, a: SendableLazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: SendableLazilyInstantiated<B>^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: Handler?, bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.renamed = renamed^        self.renamedMade = renamed?()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self, onlyIfAvailable: true) public let renamed: Handler?^    @Instantiated public let bBuilder: Instantiator<B>^    public let renamedMade: Mark?^}
	S~@Instantiable^public final class B: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: Instantiator<A>^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class Mid: Instantiable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), otherBuilder: Instantiator<A>, a: A, leaf: @escaping Handler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(reader: Reader, anyCBuilder: SendableErasedInstantiator<(), AnyC>, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Reader: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, a: SendableLazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, b: SendableLazilyInstantiated<B>) {^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: SendableLazilyInstantiated<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(otherBuilder: Instantiator<A>, a: A, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.otherBuilder = otherBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let otherBuilder: Instantiator<A>^    @Instantiated public let a: A^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, b: B) {^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, c: C) {^        self.c = c^        self.aBuilder = aBuilder^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let c: C^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, aBuilder: SendableInstantiator<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, leaf: @escaping SendableHandler, b: LazilyInstantiated<B>) {^        self.stamp = stamp^        self.b = b^        self.leaf = leaf^        self.engine = engine^        self.leafMade = leaf()^    }^^    @Instantiated public let engine: Engine^    @Received public let leaf: SendableHandler^    @Instantiated public let b: LazilyInstantiated<B>^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), c: LazilyInstantiated<C>) {^        self.stamp = stamp^        self.c = c^    }^^    @Instantiated public let c: LazilyInstantiated<C>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.bBuilder = bBuilder^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let aBuilder: SendableInstantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), bBuilder: SendableInstantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), a: A, cBuilder: SendableInstantiator<C>) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.a = a^    }^^    @Instantiated public let a: A^    @Instantiated public let cBuilder: SendableInstantiator<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping Handler) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, b: LazilyInstantiated<B>, a: LazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let b: LazilyInstantiated<B>^    @Instantiated public let a: LazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, b: B) {^        self.stamp = stamp^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, anyABuilder: SendableErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), b: B, a: A, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.a = a^        self.b = b^        self.leafMade = leaf()^    }^^    @Instantiated public let b: B^    @Instantiated public let a: A^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, anyCBuilder: SendableErasedInstantiator<(), AnyC>) {^        self.anyCBuilder = anyCBuilder^        self.anyABuilder = anyABuilder^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: SendableErasedInstantiator<(), AnyC>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, other: A, aBuilder: Instantiator<A>, leaf: @escaping Handler) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(engine: Engine, anyCBuilder: ErasedInstantiator<(), AnyC>, anyBBuilder: ErasedInstantiator<(), AnyB>) {^        self.anyBBuilder = anyBBuilder^        self.anyCBuilder = anyCBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated(fulfilledByType: "C", erasedToConcreteExistential: true) public let anyCBuilder: ErasedInstantiator<(), AnyC>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(readerBuilder: Instantiator<Reader>, anyBBuilder: SendableErasedInstantiator<(), AnyB>, anyABuilder: SendableErasedInstantiator<(), AnyA>, leaf: @escaping Handler) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.anyBBuilder = anyBBuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: SendableErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, anyBBuilder: SendableErasedInstantiator<(), AnyB>) {^        self.stamp = stamp^        self.anyBBuilder = anyBBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: SendableErasedInstantiator<(), AnyB>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), leaf: @escaping SendableHandler, other: A, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^        self.leafMade = leaf()^    }^^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), bBuilder: Instantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), cBuilder: Instantiator<C>) {^        self.stamp = stamp^        self.cBuilder = cBuilder^    }^^    @Instantiated public let cBuilder: Instantiator<C>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, c: C, b: B) {^        self.b = b^        self.c = c^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let c: C^    @Instantiated public let b: B^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(readerBuilder: Instantiator<Reader>, leaf: @escaping Handler, other: A, aBuilder: Instantiator<A>) {^        self.aBuilder = aBuilder^        self.other = other^        self.leaf = leaf^        self.readerBuilder = readerBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Forwarded public let leaf: Handler^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: B) {^        self.b = b^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let b: B^}
	S~@Instantiable^public final class B: Instantiable {^    public init(reader: Reader, c: C) {^        self.c = c^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated public let c: C^}
	S~@Instantiable^public final class Reader: Instantiable {^    public init(renamed: @escaping Handler) {^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: Handler.self) public let renamed: Handler^    public let renamedMade: Mark^}
	S~@Instantiable^public final class Mid: Instantiable {^    public init(anyABuilder: ErasedInstantiator<(), AnyA>, leaf: @escaping Handler) {^        self.leaf = leaf^        self.anyABuilder = anyABuilder^        self.leafMade = leaf()^    }^^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^    @Forwarded public let leaf: Handler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(reader: Reader, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.anyABuilder = anyABuilder^        self.reader = reader^    }^^    @Instantiated public let reader: Reader^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(aBuilder: SendableInstantiator<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.leafMade = leaf()^    }^^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	C~~B~Instantiable, @unchecked Sendable~public~75
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public init(a: SendableLazilyInstantiated<A>, leaf: @escaping SendableHandler) {^        self.leaf = leaf^        self.a = a^        self.leafMade = leaf()^    }^^    @Instantiated public let a: SendableLazilyInstantiated<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, bBuilder: SendableInstantiator<B>) {^        self.stamp = stamp^        self.bBuilder = bBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let bBuilder: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), renamed: @escaping SendableHandler, cBuilder: SendableInstantiator<C>) {^        self.stamp = stamp^        self.cBuilder = cBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let cBuilder: SendableInstantiator<C>^    public let renamedMade: Mark^}
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), midBuilder: Instantiator<Mid>) {^        self.stamp = stamp^        self.midBuilder = midBuilder^    }^^    @Instantiated public let midBuilder: Instantiator<Mid>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), other: A, aBuilder: Instantiator<A>, leaf: @escaping SendableHandler) {^        self.stamp = stamp^        self.leaf = leaf^        self.aBuilder = aBuilder^        self.other = other^        self.leafMade = leaf()^    }^^    @Instantiated public let other: A^    @Instantiated public let aBuilder: Instantiator<A>^    @Forwarded public let leaf: SendableHandler^    public let leafMade: Mark^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), readerBuilder: Instantiator<Reader>, anyABuilder: ErasedInstantiator<(), AnyA>) {^        self.stamp = stamp^        self.anyABuilder = anyABuilder^        self.readerBuilder = readerBuilder^    }^^    @Instantiated public let readerBuilder: Instantiator<Reader>^    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>^}
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public init(renamed: @escaping SendableHandler, cBuilder: SendableInstantiator<C>) {^        self.cBuilder = cBuilder^        self.renamed = renamed^        self.renamedMade = renamed()^    }^^    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableHandler.self) public let renamed: SendableHandler^    @Instantiated public let cBuilder: SendableInstantiator<C>^    public let renamedMade: Mark^}
	C~generateDependencyTree: true~Root~Instantiable, @unchecked Sendable~public~19
	S~@Instantiable^public final class List: Instantiable, @unchecked Sendable {^    public typealias Handler = @Sendable () -> Mark^^    public init(onTap: @escaping Handler, aBuilder: SendableInstantiator<A>, secondBuilder: Instantiator<A>) {^        self.secondBuilder = secondBuilder^        self.aBuilder = aBuilder^        self.onTap = onTap^    }^^    @Forwarded public let onTap: Handler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let secondBuilder: Instantiator<A>^}
	S~@Instantiable^public final class A: Instantiable, @unchecked Sendable {^    public init(bBuilder: SendableInstantiator<B>, listreader: ListReader) {^        self.listreader = listreader^        self.bBuilder = bBuilder^    }^^    @Instantiated public let bBuilder: SendableInstantiator<B>^    @Instantiated public let listreader: ListReader^}
	S~@Instantiable^public final class Grid: Instantiable, @unchecked Sendable {^    public struct Handler: Sendable {^        public init() {}^    }^^    public init(onTap: Handler, cBuilder: SendableInstantiator<C>, secondBuilder: Instantiator<C>) {^        self.secondBuilder = secondBuilder^        self.cBuilder = cBuilder^        self.onTap = onTap^    }^^    @Forwarded public let onTap: Handler^    @Instantiated public let cBuilder: SendableInstantiator<C>^    @Instantiated public let secondBuilder: Instantiator<C>^}
	S~@Instantiable^public final class C: Instantiable, @unchecked Sendable {^    public init(dBuilder: SendableInstantiator<D>, gridreader: GridReader) {^        self.gridreader = gridreader^        self.dBuilder = dBuilder^    }^^    @Instantiated public let dBuilder: SendableInstantiator<D>^    @Instantiated public let gridreader: GridReader^}
	S~@Instantiable(isRoot: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(listBuilder: Instantiator<List>, gridBuilder: Instantiator<Grid>) {^        self.gridBuilder = gridBuilder^        self.listBuilder = listBuilder^    }^^    @Instantiated public let listBuilder: Instantiator<List>^    @Instantiated public let gridBuilder: Instantiator<Grid>^}
	C~~ListReader~Instantiable, @unchecked Sendable~public~274
	C~~GridReader~Instantiable, @unchecked Sendable~public~275
	S~@Instantiable(generateDependencyTree: true)^public final class Root: Instantiable, @unchecked Sendable {^    public init(listBuilder: Instantiator<List>, gridBuilder: Instantiator<Grid>) {^        self.gridBuilder = gridBuilder^        self.listBuilder = listBuilder^    }^^    @Instantiated public let listBuilder: Instantiator<List>^    @Instantiated public let gridBuilder: Instantiator<Grid>^}
	S~@Instantiable^public final class List: Instantiable, @unchecked Sendable {^    public init(onTap: @escaping Handler, aBuilder: SendableInstantiator<A>, secondBuilder: Instantiator<A>) {^        self.secondBuilder = secondBuilder^        self.aBuilder = aBuilder^        self.onTap = onTap^    }^^    @Forwarded public let onTap: Handler^    @Instantiated public let aBuilder: SendableInstantiator<A>^    @Instantiated public let secondBuilder: Instantiator<A>^}
	C~~ListReader~Instantiable, @unchecked Sendable~public~276
	S~@Instantiable^public final class B: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), engine: Engine, aBuilder: Instantiator<A>) {^        self.stamp = stamp^        self.aBuilder = aBuilder^        self.engine = engine^    }^^    @Instantiated public let engine: Engine^    @Instantiated public let aBuilder: Instantiator<A>^}
	S~@Instantiable^public final class Mid: Instantiable, @unchecked Sendable {^    public let stamp: Stamp^    public init(stamp: Stamp = Stamp(), reader: Reader, leaf: @escaping SendableHandler, a: LazilyInstantiated<A>) {^        self.stamp = stamp^        self.a = a^        self.leaf = leaf^        self.reader = reader^        self.leafMade = leaf()^    }^^    @Instantiated public let reader: Reader^    @Forwarded public let leaf: SendableHandler^    @Instantiated public let a: LazilyInstantiated<A>^    public let leafMade: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: SendableInstantiator<B>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: SendableInstantiator<B>^    @Received public let tap: @Sendable () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: SendableInstantiator<C>, a: SendableInstantiator<A>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: SendableInstantiator<C>^    @Instantiated public let a: SendableInstantiator<A>^    @Forwarded public let tap: @Sendable () -> Void^}
	C~~C~Instantiable~public~277
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: SendableInstantiator<C>, a: SendableInstantiator<A>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: SendableInstantiator<C>^    @Instantiated public let a: SendableInstantiator<A>^    @Forwarded public let tap: @Sendable () -> Void^}
	C~~A~Instantiable~public~188
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, tap: @escaping Handler) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, tap: @escaping Handler) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Types.Handler^}
	C~~B~Instantiable~public~278
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	R~public typealias Handler = @Sendable () -> Void
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: @escaping () -> Void) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler^}
	R~public final class Engine { public init() {}
	R~}
	R~public final class Mark { public init() {} }
	S~@Instantiable^public final class A: Instantiable {^    public init(c: Instantiator<C>, b: Instantiator<B>) {^        self.b = b^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: SendableInstantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: SendableInstantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: SendableInstantiator<C>, tap: @escaping Handler) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: SendableInstantiator<C>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: SendableInstantiator<D>, tap: @escaping Handler) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: SendableInstantiator<D>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: SendableInstantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: SendableInstantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: SendableInstantiator<D>, c: SendableInstantiator<C>, tap: @escaping Handler) {^        self.tap = tap^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: SendableInstantiator<D>^    @Instantiated public let c: SendableInstantiator<C>^    @Forwarded public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class S0: Instantiable, @unchecked Sendable {^    init(s2OtherBuilder: Instantiator<S2>, m0: Instantiator<M0>) { self.m0 = m0; self.s2OtherBuilder = s2OtherBuilder }^    @Instantiated public let s2OtherBuilder: Instantiator<S2>^    @Instantiated public let m0: Instantiator<M0>^}
	C~fulfillingAdditionalTypes: [P0.self]~F0~Instantiable, P0, @unchecked Sendable~public~279
	S~@Instantiable(generateMock: true)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s2Builder: Instantiator<S2>, mark: Mark) { self.mark = mark; self.s2Builder = s2Builder }^    @Instantiated public let s2Builder: Instantiator<S2>^    @Instantiated public let mark: Mark^}
	R~public typealias Handler<Value> = (Value) -> Void
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: @escaping Handler<Int>) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler<Int>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, c: Instantiator<C>) {^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let c: Instantiator<C>^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: @escaping Handler<Int>) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler<Int>^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler<Int>) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler<Int>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler<Int>) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler<Int>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>) {^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^}
	C~~C~Instantiable~public~280
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: Mark) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, tap: Mark) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Mark^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>) {^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^}
	S~@Instantiable^public final class D: Instantiable {^    public init(a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: Mark) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	R~public typealias Handler = (() -> Void)?
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: Instantiator<B>, tap: Mark) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Mark^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, tap: @escaping Handler) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>) {^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>) {^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, tap: Handler) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: Instantiator<A>) {^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: Instantiator<B>, tap: @escaping () -> Void) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, tap: @escaping () -> Void) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, c: Instantiator<C>, tap: @escaping () -> Void) {^        self.tap = tap^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let c: Instantiator<C>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: Handler?) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, tap: Handler?) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Handler?^}
	S~@Instantiable^public final class D: Instantiable {^    public init(a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: Handler?) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, tap: Handler?) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: Instantiator<B>, tap: Handler?) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(d: SendableInstantiator<D>, b: SendableInstantiator<B>) {^        self.b = b^        self.d = d^    }^    @Instantiated public let d: SendableInstantiator<D>^    @Instantiated public let b: SendableInstantiator<B>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: SendableInstantiator<C>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: SendableInstantiator<C>^    @Received public let tap: @Sendable () -> Void^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: SendableInstantiator<D>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: SendableInstantiator<D>^    @Received public let tap: @Sendable () -> Void^}
	S~@Instantiable^public final class D: Instantiable {^    public init(b: SendableInstantiator<B>, a: SendableInstantiator<A>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.a = a^        self.b = b^    }^    @Instantiated public let b: SendableInstantiator<B>^    @Instantiated public let a: SendableInstantiator<A>^    @Forwarded public let tap: @Sendable () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: SendableInstantiator<C>, b: SendableInstantiator<B>, tap: @escaping @Sendable () -> Void) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: SendableInstantiator<C>^    @Instantiated public let b: SendableInstantiator<B>^    @Forwarded public let tap: @Sendable () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Types.Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(c: Instantiator<C>, b: Instantiator<B>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.b = b^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Types.Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable(generateMock: .public)^public final class S0: Instantiable, @unchecked Sendable {^    init(p1: any P1, p0: any P0) { self.p0 = p0; self.p1 = p1 }^    @Instantiated public let p1: any P1^    @Instantiated public let p0: any P0^}
	C~~X1~Instantiable, @unchecked Sendable~public~252
	S~@Instantiable(generateMock: .public)^public final class Home: Instantiable, @unchecked Sendable {^    public init(s1OtherBuilder: Instantiator<S1>, mark: Mark) { self.mark = mark; self.s1OtherBuilder = s1OtherBuilder }^    @Instantiated public let s1OtherBuilder: Instantiator<S1>^    @Instantiated public let mark: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, tap: @escaping () -> Void) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, tap: @escaping () -> Void) {^        self.tap = tap^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class D: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	R~public struct Handler: Sendable { public init() {} }
	S~@Instantiable^public final class A: Instantiable {^    public init(c: Instantiator<C>, b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class Other: Instantiable {^    public typealias Handler = () -> Void^    public init(press: @escaping Handler) {^        self.press = press^    }^    @Forwarded public let press: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, a: Instantiator<A>, tap: Handler, other: Instantiator<Other>) {^        self.other = other^        self.tap = tap^        self.a = a^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^    @Instantiated public let other: Instantiator<Other>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, tap: Handler?) {^        self.tap = tap^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Types.Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: Handler?) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler?^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(c: Instantiator<C>, b: Instantiator<B>, tap: @escaping () -> Void) {^        self.tap = tap^        self.b = b^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, tap: Handler?) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Received public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler, other: Instantiator<Other>) {^        self.other = other^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^    @Instantiated public let other: Instantiator<Other>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: Handler, other: Instantiator<Other>) {^        self.other = other^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^    @Instantiated public let other: Instantiator<Other>^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler, other: Instantiator<Other>) {^        self.other = other^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^    @Instantiated public let other: Instantiator<Other>^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: Instantiator<B>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Types.Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(d: Instantiator<D>, a: Instantiator<A>) {^        self.a = a^        self.d = d^    }^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let a: Instantiator<A>^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: Mark) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Mark) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Mark^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: Mark) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Mark^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Types.Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler?^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.c = c^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: () -> Void^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, tap: Handler?) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: Instantiator<C>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.c = c^    }^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, d: Instantiator<D>, b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^        self.d = d^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let d: Instantiator<D>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class D: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(b: Instantiator<B>, tap: Handler) {^        self.tap = tap^        self.b = b^    }^    @Instantiated public let b: Instantiator<B>^    @Received public let tap: Handler^}
	C~~C~Instantiable~public~281
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, a: Instantiator<A>, tap: @escaping Types.Handler) {^        self.tap = tap^        self.a = a^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Types.Handler^}
	S~@Instantiable^public final class B: Instantiable {^    public init(c: SendableInstantiator<C>, tap: @escaping Handler) {^        self.tap = tap^        self.c = c^    }^    @Instantiated public let c: SendableInstantiator<C>^    @Received public let tap: Handler^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, a: SendableInstantiator<A>) {^        self.a = a^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let a: SendableInstantiator<A>^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: SendableInstantiator<C>, b: SendableInstantiator<B>, tap: @escaping Handler) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: SendableInstantiator<C>^    @Instantiated public let b: SendableInstantiator<B>^    @Forwarded public let tap: Handler^}
	S~@Instantiable^public final class A: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, tap: @escaping () -> Void) {^        self.tap = tap^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: @escaping () -> Void) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Received public let tap: () -> Void^}
	S~@Instantiable(generateMock: .public)^public final class Root: Instantiable {^    public init(engine: Engine, c: Instantiator<C>, b: Instantiator<B>, tap: @escaping () -> Void) {^        self.tap = tap^        self.b = b^        self.c = c^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let c: Instantiator<C>^    @Instantiated public let b: Instantiator<B>^    @Forwarded public let tap: () -> Void^}
	S~@Instantiable^public final class D: Instantiable {^    public init(a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^    }^    @Instantiated public let a: Instantiator<A>^    @Received(onlyIfAvailable: true) public let tap: Handler?^}
	S~@Instantiable^public final class C: Instantiable {^    public init(engine: Engine, b: Instantiator<B>, a: Instantiator<A>, tap: Handler?) {^        self.tap = tap^        self.a = a^        self.b = b^        self.engine = engine^    }^    @Instantiated public let engine: Engine^    @Instantiated public let b: Instantiator<B>^    @Instantiated public let a: Instantiator<A>^    @Forwarded public let tap: Handler?^}
	C~fulfillingAdditionalTypes: [AlphaService.self, BetaService.self]~ZetaService~Instantiable, AlphaService, BetaService~public~
	C~generateMock: true~AardvarkInner~Instantiable~public~282
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~283,208
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: AardvarkInner, service: LazilyInstantiated<any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: LazilyInstantiated<any AlphaService>^}
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: ErasedInstantiator<(), any ZetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: ErasedInstantiator<(), any ZetaService>^}
	C~~ScreenInner~Instantiable~public~284
	C~isRoot: true~AppRoot~Instantiable~public~202
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~202
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: ZetaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ZzzInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: ZetaService^}
	C~~ZzzInner~Instantiable~public~285
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~286,196
	S~@Instantiable(generateDependencyTree: true)^public final class HolderOuter: Instantiable {^    public init(holder: ZzzInner, service: SendableErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any AlphaService>^}
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self], mockOnly: true)^public final class MidService: AlphaService, BetaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}^#endif
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~287
	C~~ScreenInner~Instantiable~public~197
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~198,202
	S~@Instantiable(generateDependencyTree: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ScreenInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: ZetaService^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self])^open class AlphaService: Instantiable, MidService, BetaService, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^public final class ZetaService: AlphaService, @unchecked Sendable {^    public override init() { super.init() }^    public static func mock() -> ZetaService { ZetaService() }^}
	C~generateMock: true~ScreenInner~Instantiable~public~288
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~289,202
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~289,202
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: any MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any MidService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ScreenInner, service: any MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any MidService^}
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^public final class MidService: AlphaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}^#endif
	C~generateMock: true~HolderInner~Instantiable~public~211
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~284,192
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~284,192
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: any AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: any AlphaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: HolderInner, service: any AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: any AlphaService^}
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~290
	S~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^public final class MidService: AlphaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}
	C~generateMock: true~ZzzInner~Instantiable~public~283
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~196
	R~public final class ZetaService: AlphaService, BetaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self], mockOnly: true)^extension ZetaService {^    public static func mock() -> ZetaService { ZetaService() }^}
	C~~ZzzInner~Instantiable~public~291
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~292,196
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ZzzInner, service: ErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "MidService") public let service: ErasedInstantiator<(), any AlphaService>^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self])^open class ZetaService: Instantiable, MidService, @unchecked Sendable {^    public init() {}^}
	C~generateMock: true~ScreenInner~Instantiable~public~213
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~293,202
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~293,202
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: (any MidService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(onlyIfAvailable: true) public let service: (any MidService)?^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ScreenInner, service: (any MidService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(onlyIfAvailable: true) public let service: (any MidService)?^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~217,192
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~217,192
	C~~AardvarkInner~Instantiable~public~294
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~208
	C~~ZzzInner~Instantiable~public~201
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~196
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^public final class ZetaService: AlphaService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}^#endif
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~286
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~295
	C~isRoot: true~AppRoot~Instantiable~public~296
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~296
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~190
	C~~ZzzInner~Instantiable~public~195
	C~isRoot: true~AppRoot~Instantiable~public~196
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~196
	C~~AardvarkInner~Instantiable~public~290
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~208
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~297,192
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~297,192
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: any ZetaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: HolderInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: any ZetaService^}
	C~~Holder~Instantiable~public~298
	C~generateDependencyTree: true~Screen~Instantiable~public~204,179
	C~isRoot: true~OuterRoot~Instantiable~public~114
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable {^    public init(holder: Holder, service: LazilyInstantiated<any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: Holder^    @Instantiated public let service: LazilyInstantiated<any BetaService>^}
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^public final class ZetaService: MidService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}^#endif
	C~~ScreenInner~Instantiable~public~299
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~202
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~300
	C~~AardvarkInner~Instantiable~public~301
	C~isRoot: true~AppRoot~Instantiable~public~218,208
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~218,208
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: AardvarkInner, service: (any AlphaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(onlyIfAvailable: true) public let service: (any AlphaService)?^}
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: AardvarkInner, service: (any AlphaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(onlyIfAvailable: true) public let service: (any AlphaService)?^}
	C~~ZzzInner~Instantiable~public~217
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~196
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self])^open class AlphaService: Instantiable, ZetaService, BetaService, @unchecked Sendable {^    public init() {}^}
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~191
	C~generateMock: true~AardvarkInner~Instantiable~public~302
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~208
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~286
	C~generateDependencyTree: true, generateMock: true~Screen~Instantiable~public~286
	C~~ScreenInner~Instantiable~public~216
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~202
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~218,208
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: AardvarkInner, service: (any AlphaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(onlyIfAvailable: true) public let service: (any AlphaService)?^}
	C~generateMock: true~ScreenInner~Instantiable~public~209
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~217,202
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~217,202
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: MidService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: ScreenInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: MidService^}
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~303
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~218
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~218
	C~generateMock: true~ScreenInner~Instantiable~public~297
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~202
	C~~ZzzInner~Instantiable~public~197
	C~isRoot: true~AppRoot~Instantiable~public~198,196
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~198,196
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: ZetaService^}
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: ZetaService^}
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~304
	C~~HolderInner~Instantiable~public~212
	C~isRoot: true~AppRoot~Instantiable~public~305,192
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~305,192
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any ZetaService^}
	S~@Instantiable(generateDependencyTree: true)^public final class HolderOuter: Instantiable {^    public init(holder: HolderInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any ZetaService^}
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~292
	C~~ScreenInner~Instantiable~public~306
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~284
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~284
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self])^open class AlphaService: Instantiable, MidService, @unchecked Sendable {^    public init() {}^}
	C~generateMock: true~ScreenInner~Instantiable~public~222
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~202
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~300
	C~~AardvarkInner~Instantiable~public~284
	C~isRoot: true~AppRoot~Instantiable~public~208
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~208
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self])^open class ZetaService: Instantiable, AlphaService, BetaService, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^public final class MidService: ZetaService, @unchecked Sendable {^    public override init() { super.init() }^    public static func mock() -> MidService { MidService() }^}
	C~~Holder~Instantiable~public~296
	C~~HolderInner~Instantiable~public~289
	C~isRoot: true~AppRoot~Instantiable~public~192
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~192
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~222
	C~generateMock: true~AardvarkInner~Instantiable~public~220
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~207,208
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: AardvarkInner, service: LazilyInstantiated<any ZetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: LazilyInstantiated<any ZetaService>^}
	C~generateMock: true~HolderInner~Instantiable~public~291
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~287,192
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~287,192
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: ErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any AlphaService>^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: HolderInner, service: ErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any AlphaService>^}
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~290
	C~generateMock: true~HolderInner~Instantiable~public~285
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~286,192
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: HolderInner, service: SendableErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any AlphaService>^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~292,192
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~292,192
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: ErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "MidService") public let service: ErasedInstantiator<(), any AlphaService>^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: HolderInner, service: ErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "MidService") public let service: ErasedInstantiator<(), any AlphaService>^}
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self], mockOnly: true)^public final class MidService: ZetaService, BetaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}^#endif
	C~generateMock: true~ScreenInner~Instantiable~public~290
	C~generateMock: true~ZzzInner~Instantiable~public~209
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~217,196
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: ZzzInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: MidService^}
	R~public final class ZetaService: MidService, BetaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self], mockOnly: true)^extension ZetaService {^    public static func mock() -> ZetaService { ZetaService() }^}
	C~generateMock: true~ScreenInner~Instantiable~public~206
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~290
	C~generateMock: true~ScreenInner~Instantiable~public~307
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~202
	C~generateMock: true~ZzzInner~Instantiable~public~299
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~196
	C~generateMock: true~ZzzInner~Instantiable~public~223
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~290,196
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~290,196
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: any BetaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ZzzInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: any BetaService^}
	R~public final class MidService: AlphaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self], mockOnly: true)^extension MidService {^    public static func mock() -> MidService { MidService() }^}
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~198
	C~~AardvarkInner~Instantiable~public~197
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~198,208
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: AardvarkInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: ZetaService^}
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~217
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~283
	C~generateMock: true~AardvarkInner~Instantiable~public~308
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~309,208
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: AardvarkInner, service: SendableErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: SendableErasedInstantiator<(), any MidService>^}
	C~~ScreenInner~Instantiable~public~310
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~306,202
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ScreenInner, service: ErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any BetaService>^}
	C~~Holder~Instantiable~public~204
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self, BetaService.self])^open class MidService: Instantiable, AlphaService, BetaService, @unchecked Sendable {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^public final class ZetaService: MidService, @unchecked Sendable {^    public override init() { super.init() }^    public static func mock() -> ZetaService { ZetaService() }^}
	C~generateMock: true~AardvarkInner~Instantiable~public~199
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~208
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~218
	C~generateMock: true~ZzzInner~Instantiable~public~206
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~311
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~311
	C~generateMock: true~ScreenInner~Instantiable~public~214
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~199,202
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: ScreenInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~297
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self])^open class ZetaService: Instantiable, AlphaService, @unchecked Sendable {^    public init() {}^}
	C~generateMock: true~AardvarkInner~Instantiable~public~300
	C~isRoot: true~AppRoot~Instantiable~public~198,208
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~198,208
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: AardvarkInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: ZetaService^}
	S~@Instantiable(generateDependencyTree: true)^public final class ScreenOuter: Instantiable {^    public init(holder: AardvarkInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: ZetaService^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~302,202
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~302,202
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: any BetaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ScreenInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: any BetaService^}
	C~~ZzzInner~Instantiable~public~212
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~312,196
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ZzzInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "MidService") public let service: any ZetaService^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~217
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~217
	C~~AardvarkInner~Instantiable~public~206
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~201
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~201
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~204
	C~isRoot: true~AppRoot~Instantiable~public~203
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~203
	C~generateMock: true~ZzzInner~Instantiable~public~211
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~296,196
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: any AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: any AlphaService^}
	C~~HolderInner~Instantiable~public~214
	C~isRoot: true~AppRoot~Instantiable~public~313,192
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~313,192
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: HolderInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	C~~HolderInner~Instantiable~public~218
	C~generateMock: true~HolderInner~Instantiable~public~199
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~192
	C~generateMock: true~ScreenInner~Instantiable~public~218
	C~isRoot: true~AppRoot~Instantiable~public~293
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~293
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~297,208
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~297,208
	C~generateMock: true~HolderInner~Instantiable~public~314
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~299,192
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class HolderOuter: Instantiable {^    public init(holder: HolderInner, service: LazilyInstantiated<any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: LazilyInstantiated<any MidService>^}
	C~~ZzzInner~Instantiable~public~299
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~284,192
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: HolderInner, service: any AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: any AlphaService^}
	C~~ScreenInner~Instantiable~public~304
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~292
	C~generateDependencyTree: true, generateMock: true~Screen~Instantiable~public~198
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^public final class MidService: ZetaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}^#endif
	C~~ScreenInner~Instantiable~public~207
	C~~ZzzInner~Instantiable~public~307
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~196
	C~~Holder~Instantiable~public~315
	C~generateDependencyTree: true~Screen~Instantiable~public~191,179
	S~@Instantiable(generateDependencyTree: true)^public final class Screen: Instantiable {^    public init(holder: Holder, service: (any BetaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: Holder^    @Instantiated(onlyIfAvailable: true) public let service: (any BetaService)?^}
	S~@Instantiable(generateDependencyTree: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ScreenInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: MidService^}
	C~generateMock: true~ScreenInner~Instantiable~public~293
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~295
	C~~ScreenInner~Instantiable~public~282
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~283,202
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ScreenInner, service: LazilyInstantiated<any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: LazilyInstantiated<any AlphaService>^}
	C~generateDependencyTree: true, generateMock: true~Screen~Instantiable~public~316
	C~generateMock: true~AardvarkInner~Instantiable~public~301
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~218,208
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: AardvarkInner, service: (any AlphaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(onlyIfAvailable: true) public let service: (any AlphaService)?^}
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~198
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~309
	C~generateMock: true~ZzzInner~Instantiable~public~219
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~317,196
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: ErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: ErasedInstantiator<(), any MidService>^}
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~199,196
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ZzzInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~294
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~316
	C~~AardvarkInner~Instantiable~public~282
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~283,208
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: AardvarkInner, service: LazilyInstantiated<any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: LazilyInstantiated<any AlphaService>^}
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~204
	C~~ScreenInner~Instantiable~public~214
	C~isRoot: true~AppRoot~Instantiable~public~199,202
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~199,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	S~@Instantiable(generateDependencyTree: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ScreenInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	C~generateDependencyTree: true, generateMock: true~Screen~Instantiable~public~216
	C~generateMock: true~ZzzInner~Instantiable~public~216
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~306
	C~~AardvarkInner~Instantiable~public~296
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~217
	C~generateMock: true~ScreenInner~Instantiable~public~304
	C~~ZzzInner~Instantiable~public~300
	C~~ZzzInner~Instantiable~public~293
	C~~ZzzInner~Instantiable~public~207
	C~~ScreenInner~Instantiable~public~297
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~202
	C~~AardvarkInner~Instantiable~public~201
	C~generateMock: true~HolderInner~Instantiable~public~204
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~192
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~192
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~202
	C~~ZzzInner~Instantiable~public~206
	C~~AardvarkInner~Instantiable~public~204
	C~generateMock: true~AardvarkInner~Instantiable~public~201
	C~generateMock: true~HolderInner~Instantiable~public~299
	C~~HolderInner~Instantiable~public~292
	C~generateMock: true~AardvarkInner~Instantiable~public~221
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~222,208
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ScreenOuter: Instantiable {^    public init(holder: AardvarkInner, service: AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: AlphaService^}
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~302
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~284,202
	C~generateMock: true~ZzzInner~Instantiable~public~316
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~196
	R~@Instantiable(fulfillingAdditionalTypes: [AlphaService.self])^open class MidService: Instantiable, AlphaService, @unchecked Sendable {^    public init() {}^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~283
	C~isRoot: true~AppRoot~Instantiable~public~201
	C~generateDependencyTree: true~Screen~Instantiable~public~201
	C~~ZzzInner~Instantiable~public~204
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~293,208
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	C~generateMock: true~ScreenInner~Instantiable~public~296
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~195
	C~isRoot: true~AppRoot~Instantiable~public~294
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~294
	C~generateMock: true~AardvarkInner~Instantiable~public~310
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~303,208
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: AardvarkInner, service: ErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(fulfilledByType: "MidService") public let service: ErasedInstantiator<(), any BetaService>^}
	C~~ScreenInner~Instantiable~public~217
	C~~ScreenInner~Instantiable~public~314
	C~isRoot: true~AppRoot~Instantiable~public~299,202
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~299,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: LazilyInstantiated<any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: LazilyInstantiated<any MidService>^}
	S~@Instantiable(generateDependencyTree: true)^public final class HolderOuter: Instantiable {^    public init(holder: ScreenInner, service: LazilyInstantiated<any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: LazilyInstantiated<any MidService>^}
	C~~HolderInner~Instantiable~public~301
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~218,192
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: HolderInner, service: (any AlphaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(onlyIfAvailable: true) public let service: (any AlphaService)?^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~312,192
	C~isRoot: true~AppRoot~Instantiable~public~302
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~302
	C~~HolderInner~Instantiable~public~207
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^public final class AlphaService: ZetaService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}^#endif
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~297
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~297
	R~public final class MidService: ZetaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^extension MidService {^    public static func mock() -> MidService { MidService() }^}
	S~@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^public final class ZetaService: MidService {^    public init() {}^    public static func mock() -> ZetaService { ZetaService() }^}
	C~~AardvarkInner~Instantiable~public~289
	R~#if DEBUG^@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self], mockOnly: true)^public final class AlphaService: ZetaService, BetaService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}^#endif
	C~~ZzzInner~Instantiable~public~209
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~217,196
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated public let service: MidService^}
	R~public final class AlphaService: MidService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^extension AlphaService {^    public static func mock() -> AlphaService { AlphaService() }^}
	C~~AardvarkInner~Instantiable~public~308
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~309,208
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: AardvarkInner, service: SendableErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: SendableErasedInstantiator<(), any MidService>^}
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~218,208
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: AardvarkInner, service: (any AlphaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(onlyIfAvailable: true) public let service: (any AlphaService)?^}
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~201
	C~~ScreenInner~Instantiable~public~283
	C~generateMock: true~Holder~Instantiable~public~221
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~222,179
	C~generateDependencyTree: true, generateMock: true~Screen~Instantiable~public~222,179
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: Holder, service: AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: Holder^    @Instantiated public let service: AlphaService^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class Screen: Instantiable {^    public init(holder: Holder, service: AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: Holder^    @Instantiated public let service: AlphaService^}
	C~generateMock: true~HolderInner~Instantiable~public~223
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~290,192
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated public let service: any BetaService^}
	C~generateMock: true~HolderInner~Instantiable~public~317
	C~fulfillingAdditionalTypes: [ZetaService.self, BetaService.self]~MidService~Instantiable, ZetaService, BetaService~public~
	C~isRoot: true~AppRoot~Instantiable~public~207
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~292
	C~isRoot: true~AppRoot~Instantiable~public~191
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~218
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~190
	C~isRoot: true~AppRoot~Instantiable~public~215
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~215
	C~generateMock: true~ScreenInner~Instantiable~public~197
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~198,202
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ScreenInner, service: ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: ZetaService^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~293
	C~~ZzzInner~Instantiable~public~318
	C~isRoot: true~AppRoot~Instantiable~public~201,196
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: (any ZetaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(onlyIfAvailable: true) public let service: (any ZetaService)?^}
	R~public final class AlphaService: ZetaService {^    public init() {}^}
	R~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^extension AlphaService {^    public static func mock() -> AlphaService { AlphaService() }^}
	C~~AardvarkInner~Instantiable~public~304
	C~generateMock: true~AardvarkInner~Instantiable~public~206
	R~@Instantiable(fulfillingAdditionalTypes: [MidService.self, BetaService.self], mockOnly: true)^extension AlphaService {^    public static func mock() -> AlphaService { AlphaService() }^}
	C~~ZzzInner~Instantiable~public~223
	C~isRoot: true~AppRoot~Instantiable~public~311,196
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~311,196
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any BetaService^}
	S~@Instantiable(generateDependencyTree: true)^public final class ScreenOuter: Instantiable {^    public init(holder: ZzzInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any BetaService^}
	C~isRoot: true~AppRoot~Instantiable~public~286
	C~generateMock: true~AardvarkInner~Instantiable~public~198
	C~~ScreenInner~Instantiable~public~315
	C~isRoot: true~AppRoot~Instantiable~public~191,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: (any BetaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(onlyIfAvailable: true) public let service: (any BetaService)?^}
	S~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self, BetaService.self], mockOnly: true)^public final class AlphaService: ZetaService, BetaService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}
	C~generateMock: true~ZzzInner~Instantiable~public~312
	C~generateMock: true~ZzzInner~Instantiable~public~306
	C~~ScreenInner~Instantiable~public~223
	C~isRoot: true~AppRoot~Instantiable~public~203,202
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~203,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "MidService") public let service: any BetaService^}
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ScreenInner, service: any BetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "MidService") public let service: any BetaService^}
	S~@Instantiable(fulfillingAdditionalTypes: [MidService.self], mockOnly: true)^public final class AlphaService: MidService {^    public init() {}^    public static func mock() -> AlphaService { AlphaService() }^}
	C~~ScreenInner~Instantiable~public~198
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~284
	C~generateMock: true~AardvarkInner~Instantiable~public~218
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~208
	C~isRoot: true~AppRoot~Instantiable~public~216,192
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~216,192
	C~generateMock: true~HolderInner~Instantiable~public~206
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~192
	C~generateDependencyTree: true, generateMock: true~Screen~Instantiable~public~204
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~305
	C~~ScreenInner~Instantiable~public~218
	C~~HolderInner~Instantiable~public~204
	C~generateDependencyTree: true, generateMock: true~ScreenOuter~Instantiable~public~207,202
	C~generateMock: true~ZzzInner~Instantiable~public~217
	C~generateDependencyTree: true, generateMock: true~HolderOuter~Instantiable~public~199
	C~~ScreenInner~Instantiable~public~212
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~297,202
	S~@Instantiable(generateDependencyTree: true)^public final class HolderOuter: Instantiable {^    public init(holder: ScreenInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: any ZetaService^}
	C~generateMock: true~Holder~Instantiable~public~212
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~312,179
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: Holder, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: Holder^    @Instantiated(fulfilledByType: "MidService") public let service: any ZetaService^}
	C~generateMock: true~ZzzInner~Instantiable~public~204
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: AardvarkInner, service: AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: AlphaService^}
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~216,196
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~216,196
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ZzzInner, service: ErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any MidService>^}
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: ErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: ErasedInstantiator<(), any MidService>^}
	C~generateMock: true~AardvarkInner~Instantiable~public~298
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~204,208
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: AardvarkInner, service: LazilyInstantiated<any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated public let service: LazilyInstantiated<any BetaService>^}
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~199
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~290,202
	C~~ScreenInner~Instantiable~public~308
	C~isRoot: true~AppRoot~Instantiable~public~294,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: SendableErasedInstantiator<(), any MidService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: SendableErasedInstantiator<(), any MidService>^}
	C~~ScreenInner~Instantiable~public~288
	C~isRoot: true~AppRoot~Instantiable~public~289,202
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~289,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: any MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any MidService^}
	S~@Instantiable(generateDependencyTree: true)^public final class HolderOuter: Instantiable {^    public init(holder: ScreenInner, service: any MidService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "AlphaService") public let service: any MidService^}
	C~generateMock: true~HolderInner~Instantiable~public~290
	C~isRoot: true~AppRoot~Instantiable~public~297,202
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: any ZetaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated public let service: any ZetaService^}
	C~~HolderInner~Instantiable~public~285
	C~isRoot: true~AppRoot~Instantiable~public~300,192
	S~@Instantiable(isRoot: true)^public final class AppRoot: Instantiable {^    public init(holder: HolderInner, service: SendableErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: HolderInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: SendableErasedInstantiator<(), any AlphaService>^}
	C~~ZzzInner~Instantiable~public~309
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~303
	R~public final class AlphaService: MidService, BetaService {^    public init() {}^}
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~215,202
	S~@Instantiable(generateDependencyTree: true)^public final class ZzzOuter: Instantiable {^    public init(holder: ScreenInner, service: SendableErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "ZetaService") public let service: SendableErasedInstantiator<(), any BetaService>^}
	C~~ScreenInner~Instantiable~public~222
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~289
	C~generateDependencyTree: true, generateMock: true~ZzzOuter~Instantiable~public~289
	C~~ZzzInner~Instantiable~public~216
	C~isRoot: true~AppRoot~Instantiable~public~198
	C~isRoot: true~AppRoot~Instantiable~public~222
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~222
	C~isRoot: true~AppRoot~Instantiable~public~303
	C~generateDependencyTree: true~Screen~Instantiable~public~303
	C~~AardvarkInner~Instantiable~public~285
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~286,208
	S~@Instantiable(generateDependencyTree: true)^public final class ScreenOuter: Instantiable {^    public init(holder: AardvarkInner, service: SendableErasedInstantiator<(), any AlphaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: AardvarkInner^    @Instantiated(fulfilledByType: "MidService") public let service: SendableErasedInstantiator<(), any AlphaService>^}
	C~generateMock: true~HolderInner~Instantiable~public~217
	C~~ZzzInner~Instantiable~public~211
	C~generateDependencyTree: true~AardvarkOuter~Instantiable~public~190,196
	S~@Instantiable(generateDependencyTree: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: any AlphaService) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(fulfilledByType: "MidService") public let service: any AlphaService^}
	C~generateMock: true~ScreenInner~Instantiable~public~310
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~303,202
	S~@Instantiable(isRoot: true, generateMock: true)^public final class AppRoot: Instantiable {^    public init(holder: ScreenInner, service: ErasedInstantiator<(), any BetaService>) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ScreenInner^    @Instantiated(fulfilledByType: "MidService") public let service: ErasedInstantiator<(), any BetaService>^}
	C~~AardvarkInner~Instantiable~public~299
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~207
	C~generateMock: true~ScreenInner~Instantiable~public~286
	C~isRoot: true~AppRoot~Instantiable~public~284
	C~generateDependencyTree: true~HolderOuter~Instantiable~public~284
	C~generateDependencyTree: true~ZzzOuter~Instantiable~public~289
	S~@Instantiable(fulfillingAdditionalTypes: [ZetaService.self], mockOnly: true)^public final class MidService: ZetaService {^    public init() {}^    public static func mock() -> MidService { MidService() }^}
	C~~AardvarkInner~Instantiable~public~195
	C~generateDependencyTree: true~ScreenOuter~Instantiable~public~222
	C~isRoot: true, generateMock: true~AppRoot~Instantiable~public~290
	C~generateMock: true~ZzzInner~Instantiable~public~318
	C~generateDependencyTree: true, generateMock: true~AardvarkOuter~Instantiable~public~201,196
	S~@Instantiable(generateDependencyTree: true, generateMock: true)^public final class AardvarkOuter: Instantiable {^    public init(holder: ZzzInner, service: (any ZetaService)?) {^        self.service = service^        self.holder = holder^    }^    @Instantiated public let holder: ZzzInner^    @Instantiated(onlyIfAvailable: true) public let service: (any ZetaService)?^}
	"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first 240 hold every value, and then the most pairs of values these many apps hold, each of the matrix's kits gives its apps; the rest follow in the set's order. A
	/// new app goes at the end, so that the seeds of the others stay.
	static let list = """
	0 1 2 3 4 5 6 7
	0 8 9 10 11 6 12
	0 13 14 15 16 17 18
	0 19 20 21 22 23 24
	0 25 21 26 27 28 29
	0 30 31 32 33
	0 34 35 36 37 38 39
	0 40 41 31 42 43 17 44
	0 45 25 46 31 47 48 49
	0 50 51 52 17 53
	0 54 55 56 17 57
	0 19 58 59 60 61 62 63 64
	0 19 65 66 61 67 68 69
	0 19 20 70 71 72 73
	0 74 75 76 77
	0 45 25 78 79 80 17 81
	0 1 82 83 84 5 85
	0 19 86 87 88 89 90
	91 45 92 93 94 95 96 47 97 17 98
	0 99 100 101 86 92 102 103 104 105 106
	0 1 107 108 109 110 111 112 113 114 115
	91 116 117 118 86 119 120 121 122 97 123 124
	0 125 92 93 126 127 128 129 130 131 132
	0 19 133 100 125 86 134 135 136 137 130 138 139
	0 40 125 140 141 142 143 144
	0 145 100 125 101 92 93 86 146 147 136 148 138 149
	91 45 150 100 92 93 151 152 153 154 97 155
	91 125 86 92 93 156 157 158 159 130 97 160
	0 150 100 125 92 93 86 161 162 163 164 165 166 167
	91 19 58 125 86 168 169 136 154 170 97 171
	0 145 100 125 172 173 174 175 176 138 177
	0 19 178 179 125 92 86 180 181 182 130 183
	91 40 125 92 93 184 185 186 187 188 97 189 190
	91 40 125 86 92 191 192 193 182 188 97 194 195
	0 40 125 92 93 196 197 198 199
	0 19 58 125 92 86 200 201 202 203 204
	0 19 58 125 92 93 205 206 207 208 209 130 210
	91 211 86 92 212 213 193 154 97 214 215
	0 19 133 100 125 92 93 216 217 186 61 218 219 220
	0 19 133 100 125 86 221 222 223 182 224 225
	91 19 58 125 86 226 227 228 229 97 230 231
	0 40 125 92 93 86 232 233 136 182 62 234
	91 150 100 125 92 93 235 236 237 238 97 239
	91 125 118 86 92 93 240 241 242 243 244 97 245
	0 19 246 125 118 247 248 242 249 250 251
	0 45 252 117 125 118 86 92 253 254 255 256
	91 257 125 118 101 86 258 259 260 261 262 244 97 263
	0 34 264 265 118 107 266 267 268 269 270
	91 19 246 125 118 271 272 273 274 275 97 276 277
	0 45 125 118 86 278 279 280 281 282 283
	0 284 265 108 285 286 287 288 289
	0 34 178 290 265 291 292 293 294 295 296
	0 34 178 290 265 107 297 298 299 300 301
	0 265 107 108 302 303 304 305 306
	0 19 307 308 309 310
	0 45 25 311 312 47 313
	0 19 58 314 315 316 67 17 317
	0 1 318 319 320 321 322
	0 25 323 31 324 325
	0 34 326 327 328 329
	0 330 331 129 332 333
	0 25 334 335 48 336
	0 25 337 338 164 23 339
	0 45 25 54 340 47 72 341
	0 40 342 343 164 17 344
	0 345 346 347 17 348
	0 349 350 351 17 352
	0 40 353 14 354 355 356
	0 19 357 358 52 359 23 360
	0 361 362 363 364 365
	0 19 45 366 367 80 68 368
	0 369 370 371 372 373 374
	0 19 20 41 375 105 376 377
	0 45 378 31 379 380
	0 54 381 382 383 384
	91 40 385 386 387 97 92 93 388 389 186 390 17
	0 92 93 391 392 393 394 17 395
	91 19 58 101 385 386 396 97 397 398 186 61 399
	91 19 178 86 400 401 136 97 402 403
	0 19 404 118 92 93 405 406 407 275 408 409
	91 19 410 118 101 86 92 93 411 412 413 97 414 415
	91 257 118 92 93 416 417 418 419 420 97 421 422
	423 424 40 425 426 427 428 429 430 431 432
	423 424 40 433 426 434 428 435 436 437
	438 424 40 439 440 441 429 430 431 442
	438 424 40 443 440 441 429 435 431 442
	438 424 40 439 440 441 430 444 445
	438 424 40 446 441 447 448 449
	438 424 40 450 440 441 451 452 442
	438 424 40 453 440 441 454 455 442
	438 424 40 446 441 451 456 457
	438 424 40 446 441 458 459 460
	438 424 40 461 440 441 451 462 442
	438 424 40 446 441 463 464 465
	91 19 466 117 118 385 467 468 97 86 469 470 471 472
	0 34 178 265 108 109 473 474 475 476 477 478
	0 34 284 107 479 480 481 482 11 477 483
	0 40 125 92 93 484 485 486 175 203 487
	0 265 108 109 107 488 489 112 490 491
	0 45 40 125 101 492 26 493 47 130 494 495
	0 125 86 92 496 497 498 130 131 499
	0 1 265 500 501 481 320 502 503
	91 34 504 265 107 108 109 505 506 481 507 97 508
	0 509 265 107 510 511 112 512 513
	91 284 1 265 107 514 515 516 512 517 97 518 519
	91 265 108 109 520 521 481 522 507 97 518 523
	0 211 265 107 108 109 524 525 112 526 527 528
	0 284 265 514 529 530 531 532 477 533
	0 125 86 534 535 223 536 537 538 539
	0 211 540 541 542 320 543
	0 34 178 265 107 544 545 112 546 502 547
	91 265 118 108 109 548 549 550 551 97 552 553
	0 284 554 265 118 108 109 555 556 557 558 559 560
	91 561 562 265 118 563 564 565 566 567 97 568
	0 34 178 265 118 108 569 570 571 572 573 574
	0 19 575 117 125 118 86 576 577 471 578 579 580 581
	91 582 265 118 583 107 584 585 586 587 588 97 589 590
	0 34 178 591 265 118 592 593 594 595 596 597
	0 598 125 118 86 599 600 601 602 603 604
	0 265 118 107 605 606 607 608 609
	0 34 610 611 265 107 612 613 614 615 616
	0 284 211 611 265 108 107 109 617 618 112 531 619 620 621
	0 265 107 622 511 112 507 502 623
	91 265 107 624 625 481 626 97 627 628
	438 629 630 631 40 632 633 634 635 636 637 638 441 639 640 641 642
	643 629 630 632 644 635 645 646 647 648 649 639 650 651 652 653
	654 629 630 631 40 632 655 656 657 658 639 659 651 660 661
	654 629 630 632 662 663 656 664 665 658 639 666 651 667 668
	438 629 630 632 669 670 647 671 441 672 652 673
	654 629 630 631 632 633 674 662 675 656 664 671 658 639 676 651 652 677
	643 629 630 632 662 678 644 679 680 646 681 682 649 639 683 652 684
	643 629 630 631 632 635 685 644 647 686 646 687 688 649 639 689 651 667 690
	654 629 630 662 691 656 664 692 658 639 693 651 667 694
	643 629 630 40 632 633 634 635 695 644 637 696 646 687 682 649 639 697 651 652 698
	438 629 630 631 632 699 700 441 639 676 651 652 701
	438 629 630 631 40 662 702 679 703 441 639 704 651 705
	438 629 630 40 632 633 674 662 706 679 707 441 639 708 651 709
	643 629 630 40 632 633 674 710 695 644 664 680 646 681 682 649 639 711 641 652 698
	654 629 630 632 633 674 662 712 656 679 713 658 639 714 651 715
	438 629 630 716 441 717 718
	438 629 630 716 719 441 720 721 722
	438 629 630 716 719 441 723 724 722
	438 629 630 716 719 441 723 660 722
	438 629 630 716 719 441 723 667 722
	438 629 630 716 719 441 725 660 726
	438 629 630 716 719 441 727 721 728
	438 729 730 731 732 441 639 733 734 735 736 737
	438 629 630 631 40 632 633 634 635 636 637 638 441 738 639 640 641 739 740 741 742
	438 629 630 716 441 738 717 743 740 741 742
	438 729 730 744 745 746 747 441 738 639 748 734 749 750 751 752 740 741 753
	754 755 756 757 758 759 760 761 762 763 764
	423 755 765 766 767 768 769 770 761 771 772 764
	754 755 765 773 774 775 758 776 771 777 778
	754 755 765 766 767 779 758 776 780 781 778
	438 782 783 784 785 759 786
	423 755 765 768 787 788 789 776 762 790 778
	423 755 756 759 768 757 788 791 762 792 793 794 795
	754 755 756 766 767 769 758 791 762 792 793 794 796
	423 755 765 768 787 788 789 791 762 797 798 799
	423 755 765 800 768 801 788 791 762 792 793 794 796
	754 755 765 757 758 789 791 762 797 802
	0 755 765 759 803 791 762 804 793 794 795
	0 805 806 118 807 808 809 421 810
	91 805 806 118 86 811 812 413 813 97 421 814
	91 805 806 86 92 815 816 817 818 97 23 819
	91 805 806 820 821 822 97 108 109 107 823 824 112 364
	0 805 806 265 108 109 107 825 826 112 827 828 518 829
	0 805 806 125 118 86 830 831 413 832 833 834
	0 805 806 334 835 836 203 837
	0 805 806 838 839 840 841 842
	0 843 844 845 846 847 848 849 850 851 852
	0 843 853 854 845 846 855 848 849 850 851 856
	91 843 853 854 845 846 855 97 848 849 850 851 856
	0 805 806 118 857 858 594 859 860 861
	0 805 806 92 93 862 863 142 864 865 203 866
	0 805 806 265 118 107 867 868 869 870 871 573 872
	0 805 806 125 86 873 874 875 538 876
	0 805 806 125 86 877 878 879 203 880
	0 881 882 883 884 885 886
	0 881 887 888 889 890 891 892 893
	0 881 894 888 895 896 897
	0 881 898 888 899 900
	0 881 901 888 902 903 904 905 906
	0 907 908 909 910 911 912
	0 881 913 914 915 916 917
	438 729 730 744 918 919 920 441 921 922 923 924 925
	0 881 926 927 928 929 930 931 932
	0 881 887 933 934 935 936 937
	0 881 938 939 940 941
	0 881 942 943 944 945
	0 881 901 946 947 948 949 950 951
	0 881 952 953 954 955
	0 881 956 957 958 959 960
	0 881 887 961 962 963 964 965 966
	0 881 967 968 895 969 970 971
	0 881 972 973 974 975 976 905 893
	0 977 978 979 980 981
	0 881 956 982 895 983 984
	0 977 985 986 987
	0 881 988 989 889 990 991
	0 881 992 993 902 994 995 996 966
	0 907 997 998 999 1000 1001 1002 1003 1004
	0 881 1005 1006 1007 1008 1009 1010
	0 881 1011 1012 889 1013 995 1014 1010
	0 881 1015 1016 1017 1018 1019 1020
	0 907 998 1021 1022 1023 1024 1003 1004
	0 907 1025 998 1026 1027 1028 1029 1030 1004
	0 881 972 1012 902 1031 1032 971
	0 907 1025 998 1026 1027 1028 1029 1003 1004
	0 907 997 998 999 1000 1001 1002 1030 1004
	0 881 1033 1034 1035 1036 1037 1038 1039
	0 881 1040 888 1041 1042
	423 1043 1044 1045 1046 1047 1048 1049
	423 1050 1051 1052 1053 1046 1054 1055 1056 1057
	423 1058 1046 1059 1060 1061 1062
	423 1050 1051 1063 1046 1064 1065 1066 1067
	423 1058 1051 1068 1069 1046 1070 1071
	423 1043 1051 1072 1073 1074 1075 1076 1077 1078 1079 1080
	423 1058 1051 1046 1081 1082 1083 1084 1085 1056 1057
	1086 1058 1051 1068 1069 1087 1088 1089 1080
	423 1043 1051 1090 1046 1091 1092 1056 1093
	1086 1050 1094 1095 1096 1097 1098
	423 1058 1051 1099 1046 1082 1083 1100 1101 1102
	423 1043 1051 1046 1047 1103 1104 1105 1106
	423 1058 1051 1068 1046 1069 1107 1108 1056 1109
	423 1058 1072 1110 1074 1069 1077 1111 1112 1113
	423 1058 1051 1046 1114 1115 1112
	423 1043 1051 1116 1046 1117 1118
	423 1058 1051 1046 1081 1119 1120 1121 1122
	423 1050 1072 1074 1123 1077 1124 1125 1079 1109
	1086 1050 1051 1063 1064 1126 1127
	423 1043 1073 1046 1045 1128
	423 1058 1051 1072 1129 1074 1130 1119 1077 1131 1132
	423 1050 1051 1133 1046 1134 1135
	423 1043 1051 1072 1090 1074 1076 1077 1136 1137
	1086 1043 1138 1139 1140
	1086 1050 1051 1141 1142 1143 1144 1145
	423 1058 1051 1130 1119 1046 1146 1147
	423 1050 1051 1072 1052 1074 1053 1077 1148 1149
	423 1050 1051 1150 1046 1052 1151 1152 1056 1080
	0 25 54 1153 1154 1155
	0 45 54 1156 47 1157 1158
	0 45 25 54 79 164 80 1159 1160
	0 19 1161 846 1162 1163
	0 357 26 1164 1165 1166
	0 25 54 1167 1154 1168
	0 25 1169 1170 1171 188 23 1172
	0 1173 26 351 1174 1175
	0 19 20 54 1176 61 1177 1178
	0 1179 79 1180 17 1181
	0 25 1182 1183 390 23 1184
	0 54 340 1185 1157 1186
	0 54 1187 1185 1188 1189
	0 25 1190 846 390 1191 49
	0 1 8 1192 320 6 1193
	0 1 1194 1195 320 6 1196
	0 45 65 31 47 1197
	0 25 1198 1199 23 1200
	0 19 20 1201 1183 61 1202
	0 19 1203 31 61 32 1204
	0 19 1205 846 61 1180 1206 1207
	0 284 509 1208 1209 531 1210
	0 25 334 1176 390 355 1211
	0 34 1212 1213 1214 321 6 1215
	0 1194 1216 10 11 6 1217
	0 1218 1219 15 16 17 1220
	0 19 58 1173 1221 154 17 1222
	0 25 1223 1183 164 17 1224
	0 25 54 1156 148 48 1225
	0 34 1226 1227 1228 364 1229
	0 34 1230 1231 1228 364 1232
	0 1190 1233 347 17 1234
	0 19 20 349 846 61 28 1235
	0 1236 31 379 1237
	0 25 1238 31 1239 1240
	0 34 1241 1242 1243 6 1244
	0 19 58 1223 31 61 68 1245
	0 19 20 1246 1247 1248
	0 1249 31 1250 1251
	0 34 1252 1253 1243 1254 6 1255
	0 34 1256 1257 1243 1254 6 1258
	0 1259 1260 76 1261 1162 1262
	0 1259 1263 76 1261 1264 1265
	0 1266 1267 1268 11 1269 1270
	0 1271 1272 1268 11 1273 1274
	0 1 1275 1276 1277 1278
	0 1 1279 1280 1281 1278
	0 19 54 1282 1283 1284
	0 45 54 1285 47 1286 1175
	0 54 1287 1288 1289
	0 19 20 307 1183 23 1290
	0 34 35 1291 37 38 1292
	0 40 1293 31 42 43 17 1294
	0 1295 31 32 1296
	0 25 1297 51 390 1298
	0 45 1259 1156 47 1165 1299
	0 46 31 351 1162 1300
	0 1301 1176 15 17 1302
	0 1303 816 1304 309 17 1305
	0 19 45 20 1306 79 359 1307 1308
	0 19 20 54 1309 67 1310 1311
	0 1312 1313 1314 1315 364 1316
	0 45 1317 1318 80 1157 1319
	0 19 58 1201 31 164 23 1320
	0 509 318 1321 84 1322
	0 45 1259 51 47 1323 69
	0 19 20 1324 846 23 1325
	0 25 1326 31 355 1327
	0 19 20 1328 26 61 72 1327
	0 19 58 1329 1330 154 1331 1332
	0 54 1333 1334 309 23 1335
	0 45 1259 1336 129 80 1286 1175
	0 45 25 1337 381 47 188 23 1338
	0 19 58 1339 31 390 17 1340
	0 13 1341 52 1342
	0 25 1343 31 1344
	0 19 58 1345 31 61 72 1225
	0 19 58 46 31 61 17 1346
	0 54 60 1334 1347 1348
	0 1349 31 129 1162 1350
	0 314 1351 1352 1353 17 1354
	0 1355 1356 1352 1353 17 1357
	0 1358 1359 1360 364 1361
	0 1362 1363 1360 364 1364
	0 1226 1321 1228 6 1365
	0 1230 1366 1228 6 1367
	0 1368 1187 1185 23 1369
	0 1173 1370 76 1371
	0 34 1212 1372 1373 84 364 1374
	0 45 1190 31 47 1375 1376
	0 1377 1378 1304 16 17 1379
	0 1380 79 1304 16 17 1381
	0 1 1382 1383 84 5 1384
	0 25 1349 1385 154 43 17 1386
	0 19 1387 1388 76 17 1389
	0 19 1387 1390 76 17 1391
	0 1349 31 129 1392 1393
	0 349 31 129 1286 1394
	0 25 342 1395 17 1396
	0 1397 51 52 17 1398
	0 265 108 109 107 1399 1400 112 1314 507 502 1401
	0 40 125 86 1402 1403 136 154 1404
	91 40 125 92 1405 1406 154 97 194 1407
	0 19 58 125 1408 1409 1410 1411
	0 40 125 86 1412 1413 136 182 1414 1415
	0 125 118 86 92 93 1416 1417 242 1418 244 1419 1420
	0 45 125 118 1421 1422 242 255 1423 1424
	0 19 1324 1425 309 1426
	0 25 314 846 62 1427 1428
	0 25 1355 846 62 1154 1429
	0 19 1430 1176 76 359 23 1431
	0 19 366 60 76 359 23 1432
	0 19 1433 1434 1435 1436
	0 19 1437 1434 383 1438
	0 1439 31 1164 1440 1441
	0 1442 31 1164 1443 1444
	0 45 1259 1445 47 1446 1447
	0 45 1259 331 47 1448 1449
	0 45 25 1450 1451 47 1452
	0 19 1453 31 1331 1454
	0 19 1455 31 1456 1457
	0 19 1458 340 351 1459 1460
	0 19 1458 1187 351 1461 1462
	0 1463 1176 1164 1464 1465
	0 1249 60 1164 1466 1467
	0 1468 1176 1334 1469 177
	0 1470 60 1334 1471 339
	0 25 1472 1473 355 1474
	0 25 1472 1475 1476 1477
	0 45 25 54 1478 1479 1480
	0 45 25 54 1481 1482 1483
	0 25 1349 1260 148 105 355 1484
	0 25 349 1263 148 105 1476 1485
	0 19 1387 14 67 1486 1487
	0 19 1387 1219 67 1488 1489
	0 19 20 1490 14 62 1491 1492
	0 19 20 1493 1219 62 1310 1494
	0 284 509 1382 1495 320 517 1496 1497
	0 284 509 82 1209 320 517 1498 1499
	0 19 20 1472 1500 105 1479 1501
	0 19 20 1472 1502 105 1482 1503
	0 1504 31 52 1505 1506
	0 1507 31 52 1508 1509
	0 34 1510 1511 1314 1512 1513 1255
	0 34 1514 1515 1314 1512 328 1258
	0 19 1516 26 1261 17 1517
	0 19 1518 26 1261 17 1519
	0 25 1472 1520 148 105 1521 1522
	0 25 1472 1336 148 105 1523 1524
	0 25 1525 31 1159 1526
	0 19 54 1527 359 1528 1529
	0 19 54 1530 359 1531 1532
	0 19 20 1472 1533 43 1331 1534
	0 19 20 1472 381 43 1456 1535
	0 19 20 1259 1378 105 1331 1536
	0 19 20 1259 79 105 1456 1537
	0 1538 26 1539 1540 1541
	0 1542 26 1539 1543 1544
	0 1259 1260 1539 1545 1546
	0 1259 1263 1539 1547 1548
	0 45 1259 1260 80 1549 1550
	0 45 1259 1263 80 1551 1552
	0 1259 1553 1486 1554
	0 1259 1555 1488 1556
	0 1557 51 15 23 1558
	0 1559 1176 129 23 1560
	0 1561 60 129 23 1562
	0 19 20 1538 1563 188 17 1332
	0 19 20 1542 1564 188 17 1565
	0 25 54 1566 154 188 1567
	0 25 54 1568 154 188 1298
	0 25 1569 31 238 1479 1570
	0 25 1571 31 238 1482 1572
	0 334 1533 1573 1574 1575
	0 334 381 1573 1576 1577
	0 1578 26 1579 1529
	0 1580 26 1581 1532
	0 19 45 1582 1583 1584 1585 1586
	0 19 45 1582 1587 1584 68 1588
	0 1589 846 1486 1590
	0 1591 846 1488 1592
	0 19 20 1433 1593 105 1479 1594
	0 19 20 1437 816 105 1482 53
	0 19 54 1595 61 1331 1596
	0 19 54 1597 61 1456 1598
	0 19 334 1599 61 1505 1600
	0 19 334 1601 61 1508 384
	0 19 1387 1378 1353 1459 1602
	0 19 1387 79 1353 1461 1603
	0 19 20 54 340 164 1331 1604
	0 19 20 54 1187 164 1456 1605
	0 34 1606 327 1513 1607
	0 284 1608 362 531 1609 1610
	0 284 1611 362 531 1612 1613
	0 1349 846 1614 1615 1616
	0 349 846 1614 1617 1618
	0 1 1619 370 320 1620 1621 1622
	0 1 1619 1623 320 1620 1624 1625
	0 25 1626 26 72 1627
	0 25 1628 26 1629 1630
	0 45 40 1259 1631 148 1479 1632
	0 45 40 1259 1633 148 1482 1634
	0 1472 1378 309 1283 1635
	0 1472 79 309 1636 1637
	0 1259 1593 1180 1165 1638
	0 1259 816 1180 89 1639
	0 19 1472 1595 61 1615 1640
	0 19 1472 1597 61 1617 1641
	0 19 20 334 1341 390 1331 1534
	0 19 20 334 51 390 1456 1535
	0 54 1642 1643 1644
	0 54 1645 1646 1647
	0 45 1259 1341 47 1528 1648
	0 45 1259 51 47 1531 1649
	0 34 838 1650 38 1651 1652
	0 34 838 1653 38 1654 1655
	0 54 1378 1353 1446 1554
	0 54 79 1353 1448 1556
	0 34 284 1656 1657 1513 1658
	0 34 284 1659 1660 328 1661
	0 1662 1445 129 1663 1664
	0 19 1538 1665 67 1666
	0 19 1542 1667 67 1668
	0 1669 31 1579 1670
	0 1671 31 1581 1672
	0 1673 1674 52 23 177
	0 1675 1676 52 23 339
	0 1677 1313 532 1678 1679
	0 1680 1681 532 1682 1683
	0 25 334 1684 1685 1686
	0 45 1687 846 1165 1638
	0 45 1688 846 89 1639
	0 25 54 1260 105 48 1689
	0 25 54 1263 105 1685 1690
	0 19 1691 26 1491 1692
	0 19 1693 26 1310 1694
	0 19 1430 31 67 32 1695
	0 19 366 31 67 379 1696
	0 45 1697 26 1288 1698
	0 45 1306 26 1699 1700
	0 34 284 1212 838 1313 517 1701 1702
	0 34 284 1212 838 1681 517 1703 1704
	0 19 1387 14 1180 1331 1705
	0 19 1387 1219 1180 1456 1706
	0 1707 26 76 1353 1446 1708
	0 1709 26 76 1353 1448 1710
	0 1711 1712 52 23 177
	0 1713 1714 52 23 339
	0 34 1372 1511 1715 372 1701 1716
	0 34 1717 1515 1715 372 1703 1718
	0 25 1719 1720 164 23 177
	0 19 1721 1722 67 1540 1723
	0 19 1724 1725 67 1543 1726
	0 25 54 1727 105 23 1728
	0 25 54 1729 105 23 1730
	0 25 1198 1593 43 17 1731
	0 25 1732 816 43 17 1172
	0 19 20 1433 1720 1521 1158
	0 19 20 1437 338 1523 1558
	0 19 1733 1341 129 170 1331 177
	0 19 1734 51 129 170 1456 339
	0 34 1212 1735 1313 320 38 1736 1737
	0 34 1212 1738 1681 320 38 1739 1740
	0 19 20 1741 1742 62 1459 1743
	0 19 20 1744 1170 62 1461 1745
	0 54 1533 1261 1375 1746
	0 54 381 1261 1747 1748
	0 1578 31 1749 1750
	0 1580 31 1751 1752
	0 45 40 1753 1341 27 80 1754
	0 45 40 1755 51 27 80 1756
	0 19 1324 1527 170 23 1757
	0 19 307 1530 170 23 1758
	0 1472 1759 1464 1760
	0 1472 1761 1466 1762
	0 1763 362 546 1764 1765
	0 1766 362 546 1767 1768
	0 45 25 1328 31 47 72 1769
	0 45 25 1770 31 47 1629 1771
	0 284 1619 1267 517 1772 1773
	0 284 1619 1272 517 1774 1775
	0 45 25 54 1187 47 1629 1776
	0 1538 31 1539 1288 1777
	0 1542 31 1539 1699 1778
	0 40 1779 1780 164 17 1224
	0 25 1781 14 165 1782 1783
	0 25 1784 1219 165 1785 1786
	0 284 1787 362 1788 364 1789
	0 284 1790 362 1788 364 1791
	0 74 1593 15 1539 1288 1302
	0 1173 816 15 1539 1699 1792
	0 1 1793 1794 1620 364 1795
	0 1 1796 1797 1620 364 1798
	0 284 8 1799 10 1800
	0 284 1194 1801 10 1802
	0 45 1345 1478 15 1803
	0 45 1182 1481 15 1804
	0 19 58 1190 1260 208 218 1805 1806
	0 19 58 1807 1263 208 218 63 1808
	0 1809 31 1810 1811
	0 1812 31 1813 1814
	0 1345 31 1185 1288 1815
	0 1182 31 1185 1699 1816
	0 19 54 1817 1818 1491 1819
	0 19 54 1820 1818 1310 1821
	0 284 838 1822 1823 1824
	0 284 838 1825 1826 1827
	0 25 1828 26 164 1479 1829
	0 25 65 26 164 1482 1830
	0 19 20 1259 1388 1459 1692
	0 19 20 1259 1390 1461 1694
	0 1831 1330 15 1545 1832
	0 1833 1285 15 1547 1834
	0 1835 1836 347 17 1837
	0 1 1838 521 321 364 1839
	0 1 1840 521 321 364 1841
	0 34 504 1842 1267 320 1843 1701 1374
	0 34 504 1844 1272 320 1843 1703 1845
	0 34 284 504 1846 1267 517 1701 1847
	0 34 284 504 1848 1272 517 1703 1849
	0 1349 1850 351 17 1851
	0 334 1341 52 1852 1853
	0 334 51 52 1347 1854
	0 34 1855 1267 1856 1857 1858 1374
	0 34 1859 1272 1856 1857 1860 1845
	0 1861 31 351 1180 23 1431
	0 1862 31 351 1180 23 1432
	0 19 314 1863 67 1540 1750
	0 19 1355 1863 67 1543 1752
	0 19 1433 1434 1157 1864
	0 19 1437 1434 1188 1865
	0 25 1190 26 164 324 1866
	0 25 1807 26 164 1159 1867
	0 19 20 334 1720 1331 1868
	0 19 20 334 338 1456 1869
	0 34 1212 369 1870 1701 1871
	0 34 1212 369 1872 1703 1873
	0 54 1874 1486 1644
	0 54 1875 1488 1647
	0 19 20 1259 1445 154 1459 1705
	0 19 20 1259 331 154 1461 1706
	0 25 54 1156 164 1876 1877 1878
	0 25 54 1879 164 1876 28 1880
	0 25 1259 1520 164 105 1881 395
	0 25 1259 1336 164 105 1882 1883
	0 1472 14 382 1884 1885
	0 1472 1219 382 1886 1887
	0 34 838 1227 482 1888 1889
	0 34 838 1231 482 1890 1891
	0 1328 31 1334 1435 1892
	0 1770 31 1334 383 1893
	0 19 45 1697 1894 1459 1705
	0 19 45 1306 1894 1461 1706
	0 25 1259 1895 376 1896
	0 25 1259 1897 1898 1899
	0 25 54 1341 164 1177 1900
	0 25 54 51 164 1901 1902
	0 40 21 1219 354 1476 1903
	0 19 1201 66 52 359 23 1904
	0 19 1905 26 1491 1906
	0 19 1907 26 1310 1908
	0 1372 362 1909 1609 1910
	0 1717 362 1909 1612 1911
	0 25 1912 26 1177 1627
	0 25 1913 26 1901 1630
	0 19 314 1914 61 309 1540 1915
	0 19 1355 1916 61 309 1543 1917
	0 1918 26 1443 1919
	0 25 1326 31 1920 1921
	0 25 1922 31 1923 1924
	0 1259 1176 1185 1283 1925
	0 1259 60 1185 1636 1926
	0 45 334 1533 80 1749 1927
	0 45 334 381 80 1751 1928
	0 1 8 362 113 1621 1929
	0 1 1194 362 113 1624 1930
	0 284 1735 521 531 1931 1932
	0 284 1738 521 531 1933 1934
	0 19 1345 1434 1614 1459 1935
	0 19 1182 1434 1614 1461 1936
	0 1669 846 1615 1892
	0 1671 846 1617 1893
	0 45 25 54 1176 47 1521 1937
	0 45 25 54 60 47 1523 1938
	0 284 8 362 531 1939 1940
	0 284 1194 362 531 1941 1942
	0 1943 362 363 364 1944
	0 19 1259 1945 67 1749 1946
	0 19 1259 1947 67 1751 1948
	0 19 45 1430 1949 80 1585 1950
	0 369 1623 371 372 1951 1952
	0 314 1156 347 1353 1953 1954
	0 1355 1879 347 1353 1955 1956
	0 19 20 1293 1247 105 1898 1245
	0 45 357 1533 347 80 23 1957
	0 45 1201 381 347 80 23 1958
	0 1538 31 1573 1959 1960
	0 1542 31 1573 1961 1962
	0 19 1963 31 61 209 1964
	0 19 1965 31 61 209 1966
	0 19 54 1967 359 1331 1878
	0 19 54 1968 359 1456 1880
	0 334 1969 1185 1469 1970
	0 334 1971 1185 1471 1972
	0 19 1973 1974 1331 395
	0 19 1975 22 1456 1883
	0 46 26 1614 1615 1750
	0 1223 26 1614 1617 1752
	0 34 1976 1313 38 1977 1978
	0 34 1976 1681 38 1979 1980
	0 25 1981 31 1239 1982
	0 25 1983 31 1984 1985
	0 54 1533 382 1435 1600
	0 284 1619 1799 1986 1652
	0 284 1619 1801 1987 1655
	0 34 1212 369 1495 482 1277 1988
	0 34 1212 369 1209 482 1281 1989
	0 19 20 1828 31 390 1585 1604
	0 19 20 65 31 390 68 1605
	0 1173 31 1334 383 1814
	0 19 410 118 92 93 1990 1991 1992 1993 1994 1995
	91 19 404 118 101 86 92 93 1996 1997 260 97 1998 1999
	423 424 40 425 426 427 428 430 464 432
	423 424 40 425 426 427 428 429 430 2000 432
	423 424 40 425 426 427 428 430 436 432
	423 424 40 425 426 427 428 429 430 431 437
	423 424 40 425 426 427 428 430 464 437
	423 424 40 425 426 427 428 429 430 2000 437
	423 424 40 425 426 427 428 430 436 437
	423 424 40 425 426 434 428 429 430 431 432
	423 424 40 425 426 434 428 430 464 432
	423 424 40 425 426 434 428 429 430 2000 432
	423 424 40 425 426 434 428 430 436 432
	423 424 40 425 426 434 428 429 430 431 437
	423 424 40 425 426 434 428 430 464 437
	423 424 40 425 426 434 428 429 430 2000 437
	423 424 40 425 426 434 428 430 436 437
	423 424 40 433 426 427 428 429 435 431 432
	423 424 40 433 426 427 428 435 464 432
	423 424 40 433 426 427 428 429 435 2000 432
	423 424 40 433 426 427 428 435 436 432
	423 424 40 433 426 427 428 429 435 431 437
	423 424 40 433 426 427 428 435 464 437
	423 424 40 433 426 427 428 429 435 2000 437
	423 424 40 433 426 427 428 435 436 437
	423 424 40 433 426 434 428 429 435 431 432
	423 424 40 433 426 434 428 435 464 432
	423 424 40 433 426 434 428 429 435 2000 432
	423 424 40 433 426 434 428 435 436 432
	423 424 40 433 426 434 428 429 435 431 437
	423 424 40 433 426 434 428 435 464 437
	423 424 40 433 426 434 428 429 435 2000 437
	438 424 40 439 440 441 429 430 2000 442
	438 424 40 443 440 441 429 435 2000 442
	438 424 40 443 440 441 435 455 445
	438 424 40 2001 440 441 458 2002 442
	0 265 107 108 2003 2004 2005 2006 2007 2008 306
	0 265 514 2009 530 1243 363 2010
	0 34 284 107 2011 2012 481 482 11 477 2013
	91 40 125 2014 2015 193 175 97 2016 2017
	0 40 125 92 93 2018 2019 2020 175 203 2021
	0 265 108 109 107 2022 2023 112 490 2024
	0 45 40 125 101 2025 26 2026 47 130 2027 2028
	0 125 86 92 2029 2030 498 130 131 2031
	0 1 265 624 625 481 320 502 2032
	91 34 504 265 107 108 109 2033 2034 481 507 97 2035
	0 509 265 107 2036 511 112 512 2037
	91 265 108 109 2038 521 481 522 507 97 518 2039
	0 284 265 2040 2041 530 531 532 477 2042
	0 125 86 2043 2044 223 536 537 538 2045
	0 211 2046 2047 2048 320 2049
	0 34 178 265 107 2050 2051 112 546 502 2052
	91 265 118 108 109 2053 2054 2055 2056 97 2057 2058
	0 284 582 265 118 108 109 2059 2060 594 2061 2062 2063
	91 2064 562 265 118 2065 2066 2067 2068 588 97 2069
	0 125 118 86 92 2070 2071 2072 244 1423 2073
	0 125 118 86 92 2074 2075 2076 579 2077 2078
	0 19 2079 117 125 118 86 2080 2081 601 249 244 2082 2083
	91 554 265 118 583 107 2084 2085 2086 2087 567 97 2088 2089
	0 2090 125 118 86 2091 2092 471 2093 2094 2095
	0 265 118 107 2096 2097 2098 2099 2100
	0 34 610 611 265 107 2101 2102 614 2103 2104
	0 284 211 611 265 108 107 109 2105 2106 112 531 619 2107 2108
	0 265 107 2109 511 112 507 502 2110
	91 265 107 500 501 481 626 97 627 2111
	643 629 630 644 40 633 634 635 2112 646 637 2113 649 639 714 641 718
	654 629 630 40 633 634 669 2112 656 647 2114 658 639 2115 652 2116
	654 629 630 631 662 2117 656 679 2118 658 2119 651 2120
	643 629 630 662 2121 644 664 696 646 681 682 649 639 2122 641 652 2123
	643 629 630 633 634 635 2124 644 647 680 646 687 682 649 2125 651 652 2126
	438 629 630 662 2127 679 2128 441 639 2129 651 2130
	438 629 630 716 441 717 2120
	438 629 630 716 719 441 727 721 722
	438 629 630 716 719 441 725 660 722
	438 629 630 716 719 441 2131 721 722
	438 629 630 716 719 441 720 721 726
	438 629 630 716 719 441 723 724 726
	438 629 630 716 719 441 723 660 726
	438 629 630 716 719 441 723 667 726
	438 629 630 716 719 441 727 721 726
	438 629 630 716 719 441 2131 721 726
	438 629 630 716 719 441 723 724 2132
	438 629 630 716 719 441 723 660 2132
	438 629 630 716 719 441 723 667 2132
	438 629 630 716 719 441 725 660 2132
	438 629 630 716 719 441 720 721 728
	438 629 630 716 719 441 723 724 728
	438 629 630 716 719 441 723 660 728
	438 629 630 716 719 441 723 667 728
	438 629 630 716 719 441 725 660 728
	438 629 630 716 719 441 2131 721 728
	438 629 630 716 719 441 720 721 2133
	438 629 630 716 719 441 723 724 2133
	438 629 630 716 719 441 723 660 2133
	438 629 630 716 719 441 727 721 2133
	438 629 630 716 719 441 725 660 2133
	438 629 630 716 719 441 2131 721 2133
	438 729 730 744 731 732 747 441 2134 2135 2136 2137 2138
	438 729 730 744 2139 2140 2141 747 2142 441 2143 2144 736 2145 2146 2147
	438 729 730 744 731 2148 747 441 2149 2150 2151 751 2152
	438 729 730 744 2139 2153 2154 747 2155 441 639 2156 2157 2158 2159 2160 2161
	438 729 730 731 2162 2163 441 639 2164 2165 736 2166
	438 729 730 744 731 732 747 441 2167 2168 2169 2170 2137 2171
	438 729 730 744 731 732 747 441 2172 734 2173 2174 2175
	438 729 730 2176 2177 2178 2179 441 2180 2181 736 2182
	438 729 730 744 731 732 747 441 639 2183 2184 2185 2186
	438 729 730 744 2187 732 2188 441 639 2189 2190 2191 2192
	438 729 730 744 2193 2194 747 441 2195 2173 2196 751 2197
	438 729 730 744 2139 731 732 747 2198 441 639 2199 734 2200 2201 751 2202 2203
	438 729 730 744 2204 732 747 441 639 2205 2206 923 2207 2137 2208
	438 729 730 744 2139 2209 2210 2211 2155 441 639 2212 734 2200 2213 751 2214 2160 2215
	438 729 730 744 2139 2176 2216 2162 2217 2218 2219 2155 441 639 2220 2168 2221 2222 2223 2160 2224
	438 729 730 744 2225 2162 2217 2218 2226 441 639 2227 2168 2228 2229 751 2230
	438 729 730 744 2139 2231 732 2232 2155 441 2233 734 2234 736 2235 2236 2237
	438 729 730 744 2187 2238 747 441 2239 2240 2241 2242
	438 729 730 744 2139 2193 732 2218 2226 2243 441 639 2244 2168 2135 2245 2246 2224
	438 729 730 744 731 2247 2248 441 639 2249 2250 2251 2252
	438 729 730 744 2139 731 732 2211 2253 441 639 2164 2200 2254 2255 2256
	654 629 630 40 633 634 669 2112 656 647 2114 658 738 639 2115 652 2257 2258 741 742
	643 629 630 631 632 662 663 644 664 2259 646 681 2260 649 738 639 704 651 724 2261 2262 741 742
	438 629 630 631 40 662 702 679 703 441 738 639 704 651 2263 740 741 742
	654 629 630 632 633 674 662 712 656 679 713 658 738 639 714 651 2264 2258 741 742
	438 629 630 716 719 441 738 723 660 2265 740 741 742
	438 629 630 716 719 441 738 2131 721 2265 740 741 742
	438 629 630 716 719 441 738 723 667 2266 740 741 742
	438 629 630 716 719 441 738 723 667 2267 740 741 742
	438 629 630 716 719 441 738 723 667 2268 740 741 742
	438 629 630 716 719 441 738 720 721 2269 740 741 742
	438 729 730 744 731 732 747 441 738 2172 734 2173 2174 2270 740 741 753
	438 729 730 744 2187 732 2188 441 738 639 2189 2190 2191 2271 740 741 753
	438 729 730 744 2139 731 732 747 2198 441 738 639 2199 734 2200 2201 751 2202 2272 740 741 753
	438 729 730 744 2139 2231 732 2232 2155 441 738 2233 734 2234 736 2235 2236 2273 740 741 753
	438 729 730 744 731 2247 2248 441 738 639 2249 2250 2251 2274 740 741 753
	423 755 756 759 768 757 788 776 762 790 2275 2276 2277
	754 755 756 766 767 769 758 776 762 790 2275 2276 2278
	423 755 765 768 787 788 789 776 762 797 798 2279
	423 755 756 768 757 788 789 791 762 797 798 2280
	423 755 756 768 757 788 789 776 762 797 798 2281
	423 755 765 768 757 788 789 791 762 797 2282
	423 755 765 768 757 788 789 776 762 797 2283
	423 755 765 768 757 788 789 791 762 792 798 2284
	423 755 765 768 757 788 789 776 762 790 798 2285
	754 755 765 759 757 758 791 762 792 793 794 796
	754 755 765 759 757 758 776 762 790 2275 2276 2278
	423 755 765 800 768 801 788 776 762 790 2275 2276 2278
	423 755 765 800 768 801 788 791 762 792 793 794 795
	423 755 765 800 768 801 788 776 762 790 2275 2276 2277
	754 755 756 757 758 789 791 762 792 764
	754 755 756 757 758 789 776 762 790 764
	754 755 765 757 758 789 776 762 797 2286
	423 755 756 768 787 788 789 791 762 797 2287
	423 755 756 768 787 788 789 776 762 797 2288
	754 755 756 787 758 789 791 762 797 2289
	754 755 756 787 758 789 776 762 797 2289
	423 755 765 768 787 788 789 791 762 797 793 794 2290
	423 755 765 768 787 788 789 776 762 797 2275 2276 2291
	754 755 756 757 758 789 791 762 797 793 794 795
	754 755 756 757 758 789 776 762 797 2275 2276 2277
	423 755 756 768 757 788 789 791 762 797 798 2284
	423 755 756 768 757 788 789 776 762 797 798 2285
	423 755 756 759 768 2292 788 791 762 792 793 794 796
	423 755 756 759 768 2292 788 776 762 790 2275 2276 2278
	423 755 756 768 757 788 789 791 762 797 2293
	423 755 756 768 757 788 789 776 762 797 2293
	0 755 765 759 803 776 762 2294 2275 2276 2277
	0 755 756 759 2295 791 762 804 793 794 795
	0 755 756 759 2295 776 762 2294 2275 2276 2277
	0 755 765 766 767 2296 791 762 804 793 794 795
	0 755 765 766 767 2296 776 762 2294 2275 2276 2277
	0 805 806 86 92 2297 2298 23 2299
	91 805 806 118 86 92 93 2300 2301 809 2302 97 421 2303
	91 805 806 118 2304 2305 2306 97 421 2307
	91 805 806 385 2308 97 2309 2310 193 23
	91 805 806 118 385 386 2311 97 2312 2313 832 421
	91 805 806 385 386 2314 97 2315 2316 23
	91 805 806 118 385 386 2317 97 2318 2319 2320 2321 421
	91 805 806 118 385 2322 97 2323 2324 418 2325 421
	0 805 806 125 118 86 92 93 2326 2327 2328 833 2329
	0 805 806 125 118 86 2330 812 413 2331 833 2332
	0 805 806 125 92 93 86 2333 127 163 2334 194 2335
	0 805 806 125 92 93 2336 127 207 817 194 2337
	0 805 806 118 92 93 2338 2339 1992 2325 833 810
	0 805 806 125 86 2340 2341 2342 194 2343
	0 805 806 125 118 92 93 86 2344 2345 413 832 833 2346
	0 805 806 118 2347 2348 869 589 2349
	0 805 806 92 93 2350 846 193 2351 194 2352
	0 805 806 125 86 2353 2354 2351 203 2355
	0 805 806 125 2356 2357 186 879 203 2358
	0 805 806 125 118 86 2359 2360 471 2361 2362
	0 805 806 118 86 2363 2364 1992 2331 2361 2365
	0 805 806 125 118 86 830 812 2321 2361 2366
	0 805 806 125 118 86 2367 2368 832 2361 2369
	0 805 806 92 93 86 391 2370 163 2334 203 2371
	0 805 806 125 86 92 93 2372 88 136 2334 203 2373
	0 805 806 125 118 92 2374 2375 832 2361 2376
	0 805 806 118 86 2377 2378 413 2321 2361 2379
	0 805 806 265 107 2380 511 112 827 305 2381
	0 805 806 265 107 2382 2383 112 2384 305 2385
	0 805 806 86 334 2386 817 203 2387
	0 805 806 65 2388 836 879 203 2389
	0 805 806 125 118 86 2390 2391 471 2392 2393
	0 805 806 118 92 86 1990 2394 2325 2392 810
	0 805 806 86 92 54 2395 223 2396 819
	0 843 844 845 846 847 848 849 850 851 856
	0 843 2397 2398 846 847 2399 2400 850 851 2401
	0 843 844 845 846 2402 848 849 850 2403 856
	0 843 2397 2398 846 2402 2399 2400 850 2403 2401
	0 843 2397 2398 846 847 2399 2400 850 851 2404
	0 843 844 845 846 2402 848 849 850 2403 852
	0 843 2397 2398 846 2402 2399 2400 850 2403 2404
	0 843 853 2405 2398 846 855 2399 2400 850 851 2401
	0 843 853 854 845 846 2406 848 849 850 2403 856
	0 843 853 2405 2398 846 2406 2399 2400 850 2403 2401
	0 843 853 854 845 846 855 848 849 850 851 852
	0 843 853 2405 2398 846 855 2399 2400 850 851 2404
	0 843 853 854 845 846 2406 848 849 850 2403 852
	0 843 853 2405 2398 846 2406 2399 2400 850 2403 2404
	91 843 853 2405 2398 846 855 97 2399 2400 850 851 2401
	91 843 853 854 845 846 2406 97 848 849 850 2403 856
	91 843 853 2405 2398 846 2406 97 2399 2400 850 2403 2401
	91 843 853 854 845 846 855 97 848 849 850 851 852
	91 843 853 2405 2398 846 855 97 2399 2400 850 851 2404
	91 843 853 854 845 846 2406 97 848 849 850 2403 852
	91 843 853 2405 2398 846 2406 97 2399 2400 850 2403 2404
	0 805 806 125 118 92 2374 2407 2321 2361 2408
	0 977 2409 2410 2411 2412
	0 907 997 2413 2414 2415 2416 2417
	0 907 908 2418 2419 2420 2421
	0 907 2422 998 2423 2424 2425
	0 907 2426 2427 1022 2428
	0 907 997 2429 910 2424 2425
	0 2430 2431 2432 2433 2434 2435 2436
	0 977 2422 2437 2438 2439 2440 2441
	438 729 730 744 2176 2442 919 920 441 639 2443 2173 750 751 2444
	0 907 2445 2446 2447 2448 2449 2450
	0 907 997 2429 2451 2452 2453 2454
	0 2430 2431 2432 2455 2456 2457 2458 2459
	0 907 997 2460 999 2457 2416 2461
	0 907 2422 2433 2462 2463 2464
	0 907 2465 2466 2419 2467 2468
	0 2430 2431 2432 2469 910 2470 2471
	0 907 2422 2472 2414 2473 2474 2461
	0 907 997 2429 2475 2476 2453 2425
	0 907 2465 2477 2478 2479 2480
	0 907 2465 2481 2419 2482 2480
	0 907 998 2483 2484 2428
	0 907 997 998 2423 2424 2425
	0 907 2485 1021 2486 2487 2488
	0 907 997 2489 2490 2457 2491 2492
	0 907 2422 998 999 1000 2425
	0 907 2422 2429 2414 2493 2425
	0 907 997 2472 2414 2494 2474 2461
	0 907 997 2495 910 1000 2425
	0 907 2422 2496 910 2463 2454
	0 977 2497 2498 2499 2500 2501
	0 907 908 2418 2502 2503 2421
	0 907 908 2504 2419 2457 2505 2506
	438 729 730 2507 919 441 639 921 2508 736 2509
	0 907 997 998 2510 2424 2425
	0 907 997 2433 2462 2463 2464
	0 907 2413 2511 2512 2513 2514
	0 2430 2431 2515 2516 2419 2457 2517 2518 2519
	0 907 997 998 2520 1000 2425
	0 907 908 909 2419 2521 912
	0 907 997 2522 2523 2476 2524 2525
	0 907 997 2429 2526 2476 2453 2425
	0 907 2527 2419 2457 2528 2529
	0 907 997 998 2530 2531 2525
	0 907 2426 2511 2532 2428
	0 907 997 2522 2533 2534 2525
	0 2430 2431 2515 998 1026 1027 2518 2535
	0 2430 2431 2515 2466 2451 2452 2517 2518 2536
	0 2430 2431 2515 2433 2537 2538 2518 2539
	0 907 908 2540 910 2541 2542 912
	0 2430 2431 2432 2543 2419 2544 2545
	0 907 908 2418 2546 2547 2421
	0 907 997 2433 2548 2549 2550
	0 907 2426 2551 2476 2528 2428
	0 907 2422 2552 2447 2553 2554 2425
	0 907 997 2496 2419 2555 2454
	0 907 997 2429 2556 2493 2425
	0 907 997 2496 2419 2557 2454
	0 907 997 2429 2558 1000 2425
	0 907 2465 2559 2447 2560 2561 2468
	0 907 2465 2562 2537 2563 2564
	0 907 908 2433 2565 911 2566
	0 977 2422 2437 2567 2568 2569
	0 907 2570 2419 2571 2572
	0 907 997 2413 2414 2415 2573 2417
	0 907 2422 2496 2419 2555 2454
	0 907 997 998 2490 2574 2525
	1086 1043 1051 2575 1116 2576 2577
	1086 1043 1051 2575 1116 2576 2578
	423 1058 1046 1059 1060 1061 2579
	423 1043 1051 1072 1047 1074 1091 1077 2580 2581 2582
	423 1050 1051 1063 1046 1064 1065 2583 2584
	423 1043 1051 1103 1046 1047 2585 2586
	423 1043 1051 1103 1046 1047 2585 2587
	423 1043 1051 1072 2575 1074 2588 1077 2589
	423 1043 1051 2575 1075 1076 1046 2590 2591
	423 1043 1051 2575 1075 1076 1046 2590 2592
	423 1050 1051 1072 2593 1074 2594 1077 2595 2596 2597
	423 1050 1051 1072 2593 1074 2594 1077 2595 2598 2599
	423 1043 1073 1046 2600 2601 2602 2603
	423 1043 1073 1046 2600 2601 2604 2605
	423 1050 1051 1046 1063 1064 2606 1056 1109
	423 1043 2607 1046 1073 2608 2609 1056 1093
	423 1043 1051 1090 2610 2611 1046 2612 2613 1056 1080
	423 1043 1051 1090 2610 2611 1046 2612 2614 1056 1080
	423 1050 1072 2615 1074 1064 1077 2616 2617 2618
	423 1050 1072 2615 1074 1064 1077 2616 2619 2620
	423 1043 1051 1046 1047 1103 1104 2621 2622
	423 1050 1051 2593 1046 2594 2623 2624
	423 1058 1051 1099 1114 1046 2625 2626
	1086 1043 1047 2627 2628 1089 1109
	423 1050 1051 1072 2593 1074 2594 1077 2629 1079 1080
	423 1043 1073 2600 1046 2630 2631
	423 1043 1051 1046 1047 1091 2632
	1086 1058 1059 1060 2633 2634 2635
	423 1050 1051 1150 1046 1052 2636 2637 1056 1093
	423 1058 1051 1068 1046 1069 1131 2638 2639
	423 1058 1051 1068 1046 1069 1131 2640 2641
	423 1050 1051 1063 1064 1046 2642 2643 1056 2644
	423 1050 1051 1063 1064 1046 2642 2645 1056 2644
	423 1050 1046 1094 2646 2647 2648 1056 1109
	423 1043 1051 1046 2575 2588 2649 1056 1093
	1086 1043 1051 1073 1075 1076 2650 2651 2652
	1086 1043 1051 1073 1075 1076 2650 2653 2654
	423 1058 1072 1110 1074 1069 1077 2655 2656 1079 1080
	423 1058 1051 2657 1046 1060 2658
	423 1050 1051 1063 1046 1064 2659 2660 1056 1109
	423 1043 1051 1046 1047 1103 2661 2662
	1086 1050 1051 1063 1064 2663 2664
	423 1043 2600 1046 1073 2650 2665
	423 1043 2600 1046 1073 2650 2666
	423 1043 1051 1091 1046 1047 2667 2668 2669
	423 1043 1051 1091 1046 1047 2667 2670 2671
	423 1043 1051 1072 1073 1074 1075 1076 1077 2649
	423 1043 1051 1046 1090 1091 2672
	423 1043 1051 1072 2575 1074 2588 1077 2673 1079 1057
	423 1043 1051 1047 1046 2610 2611 2674 1056 1093
	423 1058 1051 1072 1099 1074 1114 1077 1107 2624
	423 1058 1051 1114 1046 1099 2675 2676 1056 1080
	1086 1050 1051 1063 1064 2677 2678 2679
	1086 1050 1051 1063 1064 2677 2680 2681
	423 1058 1046 1110 1069 2682
	423 1058 1051 1072 2657 1074 1060 1077 2683 2684 2685
	423 1058 1051 1072 2657 1074 1060 1077 2683 2686 2687
	1086 1043 1047 2627 2688
	423 1050 1051 1063 1046 1064 2689 2581 2648
	423 1043 1051 1073 1075 1076 1046 2690 2691
	423 1050 2692 1046 2594 2693 2694
	423 1043 1051 1116 1046 1073 2695 1056 1080
	423 1043 1051 1091 1046 1090 2696 2697 2698
	423 1043 1051 1072 2699 1074 2700 1077 2701 1098
	423 1050 2692 2594 1046 2702 2703 2704
	423 1058 1051 2657 1060 1046 2705 1056 1057
	423 1058 1051 1068 1069 1046 2706 2707
	423 1058 1051 1068 1069 1046 2706 2708
	423 1043 1073 2607 1046 2709 2710 2711
	423 1043 1073 2607 1046 2709 2712 2713
	423 1043 1047 2627 1046 2632
	423 1058 1051 1072 1068 1074 1069 1077 2714
	423 1043 1051 1072 1090 1074 2610 2611 1077 2715 2716 1079 1080
	423 1043 1051 1072 1090 1074 2610 2611 1077 2715 2717 1079 1080
	423 1043 1051 1103 1046 1047 2709 2718 2719
	423 1043 1051 1103 1046 1047 2709 2720 2721
	423 1058 1051 2722 1046 1081 2723 2694 1056 1093
	423 1043 1051 1090 1046 2610 2611 2724 2725
	423 1043 1051 1090 1046 2610 2611 2724 2726
	423 1050 1051 1094 1046 2727 2728 2729 1085
	1086 1058 1051 2657 1060 2730
	423 1058 1051 1046 2657 1060 2731 2732 1056 1109
	423 1050 1051 1072 1052 1074 1053 1077 2733 1112 2734
	423 1043 1051 1075 1076 1046 2575 2735 2736 2737
	423 1043 1051 1075 1076 1046 2575 2735 2738 2739
	1086 1043 1073 2740 2741 1128 2742
	423 1050 1051 1046 1063 1064 2743 2744 1056 1093
	423 1050 1051 1046 1063 1064 2743 2745 1056 1093
	423 1043 2627 1046 1047 2746 1056 1093
	423 1043 1073 2740 2741 1046 2747
	423 1050 2615 1046 1064 2748 2749 1056 1057
	423 1050 2615 1046 1064 2748 2750 1056 1057
	423 1050 1051 1063 1064 1046 2751 2752 1056 1080
	423 1050 1051 1063 1064 1046 2751 2753 1056 1080
	423 1058 1051 1081 1046 1114 2754 1098 1056 2644
	1086 1043 1051 2755 2756 2757 1101 2758
	423 1043 1051 1073 2588 1046 2759 1056 1057
	423 1050 1046 1094 1095 1096 2760 1112 1113
	423 1050 1051 1046 2593 2594 2761 2762
	1086 1043 1051 1090 2610 2611 2763 2764
	1086 1043 1051 1090 2610 2611 2763 2765
	423 1058 1051 1072 1068 1074 1069 1077 2766
	423 1043 2767 2700 1046 2768 1102 1056 1080
	423 1043 1051 1116 1046 2575 2743 2769 2770
	423 1043 1051 1116 1046 2575 2743 2771 2772
	1086 1050 1051 1063 1064 1151 2773 2774
	1086 1050 1051 1063 1064 1151 2775 2776
	423 1058 1046 1110 1069 2777 2778 1056 1080
	423 1058 1046 1110 1069 2777 2779 1056 1080
	423 1043 1047 1138 1046 2780 2781
	423 1050 1051 1046 1094 1053 2782 1108
	423 1058 1051 1068 1046 1069 2783 2784
	1086 1058 1051 1068 1069 2785 1089 1080
	423 1058 1051 1072 1068 1074 1069 1077 2786 2787
	423 1043 1051 1073 1116 1046 2788 2789 1056 1093
	423 1043 1051 1073 1116 1046 2788 2790 1056 1093
	1086 1058 1051 2657 1060 2791 2792 2793
	1086 1058 1051 2657 1060 2791 2794 2795
	423 1043 1072 1047 1074 1138 1077 2580 2648 1079 1109
	423 1043 1046 1073 2600 2796 2703 2704
	423 1058 1051 1068 1046 1069 2797 2798 1056 1057
	423 1050 1051 1063 1064 1046 2785 1056 1080
	423 1043 1051 1046 1047 1103 2799 2676
	423 1043 1051 2575 1046 2588 2695
	423 1050 1051 1072 1063 1074 1064 1077 2800 2801
	1086 1058 1051 2657 1060 1120 2802 2803
	1086 1058 1051 2657 1060 1120 1121 1122
	423 1050 1072 2615 1074 1064 1077 1078
	423 1050 2615 1046 1064 2804 2805
	423 1050 2615 1046 1064 2804 2806
	423 1050 1046 1094 1095 1096 2807 2626 1056 1109
	423 1043 1051 1091 1046 1047 2601 2602 2808
	423 1043 1051 1091 1046 1047 2601 2604 2809
	423 1058 1110 1069 1046 2810 2582
	423 1043 1051 1072 1090 1074 1091 1077 2811
	423 1043 1051 1075 1076 1046 2575 2812
	423 1058 1051 1099 1046 1114 1100 2758
	423 1058 1072 1099 1074 2813 1077 2814 2581 2664
	1086 1058 1059 1060 2815 2634 2816
	1086 1043 1073 2600 2747 1089 1093
	1086 1043 1051 2575 1075 1076 2817 2818
	1086 1043 1051 2575 1075 1076 2817 2819
	1086 1043 1047 2627 1136 1137
	1086 1043 1047 2627 1136 2820
	423 1050 1051 1052 1046 1053 2821 2732 1056 1109
	423 1058 1051 1072 2657 1074 1060 1077 2822 1079 1109
	423 1043 1044 1045 1046 1047 2823 2824 1056 1080
	423 1043 1044 1045 1046 1047 2823 2825 1056 1080
	1086 1058 1110 1069 2826
	423 1043 1051 1046 1073 1116 2827 2828 1056 1109
	423 1043 1051 1046 1073 1116 2827 2829 1056 1109
	1086 1043 1073 2600 2830
	423 1050 2615 1046 1064 2831
	423 1050 2692 1046 2594 2832 2833
	423 1050 2692 1046 2594 2832 2834
	423 1058 1051 1068 1046 1069 1126 2835 1056 1080
	423 1058 1051 1068 1046 1069 1126 2836 1056 1080
	423 1050 2692 2594 1046 2837
	423 1058 1051 1068 1046 1069 2838 1056 1109
	423 1043 1046 1073 2740 2741 2839 2840 1056 1093
	423 1043 1046 1073 2740 2741 2839 2841 1056 1093
	423 1058 1051 2657 1060 1046 2842
	423 1043 1051 1091 1046 1090 2843 2844 2845
	423 1043 1051 1091 1046 1090 2843 2846 2847
	423 1050 1051 1072 1063 1074 1064 1077 2848
	423 1050 1072 2615 1074 1064 1077 2849 1113 1079 1057
	423 1043 1051 1072 2575 1074 1116 1077 2850 1079 1093
	1086 1043 1051 2699 2700 2851 2637 1089 1093
	423 1058 1046 1110 1069 2852
	423 1058 1110 1046 1069 2853 2676 1056 1080
	423 1043 1072 2767 1074 2700 1077 2854 2634 2626
	423 1050 1051 1063 1064 1046 2855 2656
	423 1058 1051 1046 1068 1069 2723 1085 1056 1057
	423 1058 1110 1046 1069 2856 2634 2816
	423 1058 1051 1072 1068 1074 1069 1077 2857 2858
	1086 1058 1110 1069 2859 2697 2624
	423 1050 1051 1046 1063 1064 2860 2861 2862
	423 1058 1110 1069 1046 2675 2863 2694
	423 1050 1051 1063 1046 1064 2864 2626
	423 1058 1051 1046 1068 1069 2865 2698 1056 1080
	423 1058 1051 1068 1046 1069 1107 2637
	423 1058 1110 1069 1046 2866 1101 1102
	423 1050 1051 1063 1046 1064 2867 2862
	423 1058 1051 1072 1068 1074 1069 1077 2859 1108
	423 1043 1072 1047 1074 2627 1077 2868 2703 2704
	1086 1050 1051 1052 2727 2728 2869 2870
	1086 1050 1051 1052 2727 2728 2869 2871
	423 1050 1051 1046 1134 2728 2872 1056 1093
	423 1043 1051 1116 1046 1117 2873
	423 1058 1051 1130 1119 1046 1129 2874 2875 1056 1109
	423 1043 2876 2756 1046 2877
	423 1058 1051 1046 1130 1119 2878 2879
	423 1050 1051 1053 1046 2880 2656
	423 1058 1051 1046 1081 1119 1120 2802 2803
	423 1050 1072 1074 1123 1077 1124 2881 1079 1109
	1086 1050 1051 1063 1064 1126 2882
	1086 1043 1051 2575 2588 2883 2732 1089 1109
	423 1058 1051 1099 1046 2722 2884
	423 1050 1051 1072 1052 1074 1150 1077 2885 2886
	423 1058 1051 1046 1068 1069 2887 2888
	423 1058 1051 1046 1068 1069 2887 2889
	423 1043 1046 1047 1138 2890 2858 1056 1080
	1086 1050 1051 1141 1142 2891 2892 2893
	1086 1050 1051 1141 1142 2891 2894 2895
	423 1050 2692 2594 1046 1097 1098 1056 2644
	423 1043 1051 2610 2611 1046 2896 2897
	423 1043 1051 2610 2611 1046 2896 2898
	423 1058 1051 1072 1129 1074 1130 1119 1077 1131 2899
	423 1043 1051 2699 2700 1046 2900 2901
	423 1058 1051 1046 1082 1083 2902 1055
	1086 1058 1129 2903 2904 2905
	423 1058 1099 2906 2907 1046 2731 1085
	423 1043 1051 1072 1090 1074 1076 1077 1136 2820
	423 1050 2908 1046 1094 2909 2624
	423 1050 1051 2593 1046 2594 2855 2634
	423 1058 1051 1129 2910 1046 2911 2912
	423 1058 1051 1129 2910 1046 2911 2913
	423 1050 1141 2914 2915 1046 2849 1113 1056 1057
	423 1050 1051 1141 1046 1133 2916 2917
	423 1050 1051 1141 1046 1133 2916 2918
	423 1043 1051 2588 1046 2827 2919
	423 1043 1051 2588 1046 2827 2920
	1086 1058 1051 1114 2921 1089 1093
	423 1043 1072 1073 1074 1045 1077 2922 2582 1079 1093
	423 1058 1051 2722 1046 1081 2923 2924 2925
	423 1058 1051 2722 1046 1081 2923 2926 2927
	423 1043 1051 1072 1090 1074 2610 2611 1077 2928 2929
	423 1043 1051 1072 1090 1074 2610 2611 1077 2928 2930
	423 1050 1051 1094 1046 1150 2931 2862 1056 1080
	423 1043 1051 1046 2575 2611 2673
	1086 1058 1051 2932 1083 2933
	423 1043 1051 1090 1076 1046 2934 1056 1057
	423 1043 1051 1046 1075 1076 2935
	423 1043 1046 2627 2936
	423 1043 1051 1090 1046 1076 2937
	1086 1043 1051 2575 2611 2938 2939
	423 1043 1051 1072 2699 1074 2700 1077 2940 2941
	423 1043 1051 1072 2699 1074 2700 1077 2940 2942
	423 1050 1051 1046 1094 2727 2728 2943
	423 1058 1051 1072 1074 1082 1083 1077 2944 2945
	423 1058 1051 1072 1074 1082 1083 1077 2944 2946
	1086 1058 1129 2947 2948 2949 2697 2637
	423 1050 1051 1142 1046 1141 2950 1101
	1086 1050 1051 1052 2951 2952 2953 2954
	1086 1050 1051 1052 2951 2952 2955 2956
	423 1043 1051 1046 1090 1091 2957
	423 1043 1051 2575 1075 1076 1046 2958 1102 1056 1080
	423 1043 1051 1116 1046 2959 2960
	423 1043 1051 1116 1046 2959 2961
	423 1058 1051 1129 1046 2962 2963 1112 1113
	1086 1043 1051 2575 1116 2938
	423 1058 1051 2722 1046 1081 2683 2685 1056 1057
	423 1058 1051 2722 1046 1081 2683 2687 1056 1057
	423 1043 1051 1046 2575 1116 2964 2734 1056 1080
	423 1058 1051 2932 1046 1130 1119 2965 2966 2967
	423 1058 1051 2932 1046 1130 1119 2965 2968 2969
	423 1050 1141 2970 1046 2971 2581 2648
	423 1058 1051 2657 1046 1060 2636 2697 2637
	423 1043 2740 2741 1046 2972
	423 1043 1051 1072 1074 1103 1077 2973 2974
	1086 1050 1051 1141 1142 1143 2975 2976
	423 1050 1051 1134 2728 1046 2977 2978
	423 1058 1051 1082 1083 1046 2935 2658
	423 1058 1051 1081 1046 1119 1100 1101 2660
	423 1050 1051 1046 1134 2728 2979
	423 1050 1072 1074 1095 1096 1077 2864 2635
	423 1058 1046 1099 2813 2980 1056 1080
	1086 1043 1051 1090 1076 2880 2634 2816
	423 1058 1051 1072 1081 1074 1119 1077 2865 2697
	1086 1043 2876 2756 2981 2581
	423 1050 1051 1046 1052 2727 2728 2982 2703
	423 1058 1051 1130 1119 1046 1146 2983
	423 1043 1051 1103 1046 1047 2984 1113
	423 1058 1051 2932 1083 1046 2985 1056 1057
	423 1058 1051 1072 1129 1074 2910 1077 2986 2987
	423 1058 1051 1072 1129 1074 2910 1077 2986 2988
	423 1058 1051 1114 1046 2735 2737
	423 1058 1051 1114 1046 2735 2739
	423 1058 1051 1072 1129 1074 1130 1119 1077 2989 2990
	423 1058 1051 1072 1129 1074 1130 1119 1077 2989 2991
	423 1043 1051 1072 2699 1074 2700 1077 2992 1112
	423 1050 1051 1072 1052 1074 1053 1077 1148 2993
	423 1050 1051 1046 1134 1133 2832 2994 2995
	423 1050 1051 1046 1134 1133 2832 2996 2997
	1086 1043 1051 2699 2700 2998 2999
	1086 1043 1051 2699 2700 2998 3000
	423 1058 1051 2932 2910 1046 3001
	423 1050 1051 1150 1046 1052 1151 3002 1056 1080
	423 1050 1051 1046 1094 1150 3003 3004
	423 1050 1051 1046 1094 1150 3003 3005
	423 1050 1051 1052 1046 2727 2728 3006 3007 3008
	423 1050 1051 1052 1046 2727 2728 3006 3009 3010
	423 1050 1051 1072 1134 1074 1142 1077 3011 2862 1079 1080
	423 1058 1099 1046 2906 2907 2986 3012
	423 1058 1099 1046 2906 2907 2986 3013
	423 1043 1051 1072 2699 1074 2700 1077 3014 3015
	423 1043 1051 1072 2699 1074 2700 1077 3014 3016
	423 1050 1051 1141 1133 1046 3017 2634 2656
	423 1058 1051 1046 1068 1069 3018
	423 1050 1051 1072 1074 1150 1077 2943
	423 1050 1123 1046 1141 2950 1101 1102
	1086 1050 1051 1134 3019 2951 2843 3020 1089 1080
	1086 1050 1051 1134 3019 2951 2843 3021 1089 1080
	423 1058 1051 2722 1046 1081 2693 2694
	423 1058 1051 1046 1081 1082 1083 3022 2664
	423 1050 1051 1052 1046 2727 2728 3023 3024
	1086 1050 1051 1134 1142 3025 2634
	423 1050 1051 1141 1046 1133 3026
	423 1058 1051 2722 1046 1081 3027 3028
	423 1043 1051 1072 1090 1074 1076 1077 3029 3030
	423 1043 1072 1047 1074 2741 1077 3031 3032 1079 1109
	423 1043 1072 1047 1074 2741 1077 3031 3033 1079 1109
	423 1058 2903 1046 1129 3034 2861 2862
	423 1043 1051 2755 2756 1046 3035 3036
	423 1043 1051 2755 2756 1046 3035 3037
	423 1043 1051 1046 2755 2756 3038 3039
	423 1043 1051 1046 2755 2756 3038 3040
	423 1050 1123 1046 1141 3041 2637 1056 1093
	423 1058 1051 1081 2722 1046 3042
	423 1050 2615 1046 1064 2677 2678
	423 1050 2615 1046 1064 2677 2680
	423 1043 1047 1138 1046 3043 2863 2732
	423 1043 1072 2767 1074 2700 1077 3044 3045
	423 1050 1051 1052 2951 1046 3046 1056 1080
	423 1050 1051 1094 1046 2727 2728 2702 2703 2704
	423 1058 3047 1046 1099 3048 2697
	423 1058 1051 1081 1046 2722 3049
	423 1058 1051 1046 1068 1069 3050
	423 1058 1051 1072 1129 1074 1130 1119 1077 3051 3052 1079 1093
	423 1058 1051 1072 1129 1074 1130 1119 1077 3051 3053 1079 1093
	"""
}
