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

/// The sources of `SafeDIToolLibraryOwnTreeBlockerTests`’ apps by name, written as `libraryOwnTreeAppSources` are.
let libraryOwnTreeBlockerSources: [String: String] = [
	"loop-mates-hold-each-others-builder": #"""
	// module: App package: shop

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(chatRouter4: ChatRouter4) {
	        self.chatRouter4 = chatRouter4
	    }

	    @Instantiated public let chatRouter4: ChatRouter4
	}

	@Instantiable
	public final class ChatRouter4: Instantiable, @unchecked Sendable {
	    public init(tableClient6: TableClient6, chatRouter4Builder: Instantiator<ChatRouter4>) {
	        self.tableClient6 = tableClient6
	        self.chatRouter4Builder = chatRouter4Builder
	    }

	    @Instantiated public let tableClient6: TableClient6

	    @Instantiated public let chatRouter4Builder: Instantiator<ChatRouter4>
	}

	@Instantiable
	public final class TableClient6: Instantiable, @unchecked Sendable {
	    public init(homeCache27: HomeCache27, feedModel9: FeedModel9) {
	        self.homeCache27 = homeCache27
	        self.feedModel9 = feedModel9
	    }

	    @Instantiated public let homeCache27: HomeCache27

	    @Instantiated public let feedModel9: FeedModel9
	}

	@Instantiable
	public final class FeedModel9: Instantiable, @unchecked Sendable {
	    public init(tableStore11Builder: SendableInstantiator<TableStore11>, imageService29Builder: SendableInstantiator<ImageService29>) {
	        self.tableStore11Builder = tableStore11Builder
	        self.imageService29Builder = imageService29Builder
	    }

	    @Instantiated public let tableStore11Builder: SendableInstantiator<TableStore11>

	    @Instantiated public let imageService29Builder: SendableInstantiator<ImageService29>
	}

	@Instantiable
	public final class TableStore11: Instantiable, @unchecked Sendable {
	    public init(homeCache27: HomeCache27, imageService29Builder: SendableInstantiator<ImageService29>, feedModel9: FeedModel9) {
	        self.homeCache27 = homeCache27
	        self.imageService29Builder = imageService29Builder
	        self.feedModel9 = feedModel9
	    }

	    @Received public let homeCache27: HomeCache27

	    @Received public let imageService29Builder: SendableInstantiator<ImageService29>

	    @Instantiated public let feedModel9: FeedModel9
	}

	@Instantiable
	public final class HomeCache27: Instantiable, @unchecked Sendable {
	    public init(chatRouter4Builder: Instantiator<ChatRouter4>) {
	        self.chatRouter4Builder = chatRouter4Builder
	    }

	    @Instantiated public let chatRouter4Builder: Instantiator<ChatRouter4>
	}

	@Instantiable
	public final class ImageService29: Instantiable, @unchecked Sendable {
	    public init(tableStore11Builder: SendableInstantiator<TableStore11>) {
	        self.tableStore11Builder = tableStore11Builder
	    }

	    @Received public let tableStore11Builder: SendableInstantiator<TableStore11>
	}
	"""#,
	"ring-of-received-builders-through-library-type": #"""
	// module: App package: shop

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(mid: Mid) {
	        self.mid = mid
	    }

	    @Instantiated public let mid: Mid
	}

	@Instantiable
	public final class Mid: Instantiable, @unchecked Sendable {
	    public init(anyABuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, anyCBuilder: SendableInstantiator<C>) {
	        self.anyABuilder = anyABuilder
	        self.bBuilder = bBuilder
	        self.anyCBuilder = anyCBuilder
	    }

	    @Instantiated public let anyABuilder: SendableInstantiator<A>

	    @Instantiated public let bBuilder: SendableInstantiator<B>

	    @Instantiated public let anyCBuilder: SendableInstantiator<C>
	}

	@Instantiable(generateDependencyTree: true)
	public final class A: Instantiable, @unchecked Sendable {
	    public init(bBuilder: SendableInstantiator<B>, leaf: Leaf) {
	        self.bBuilder = bBuilder
	        self.leaf = leaf
	    }

	    @Received public let bBuilder: SendableInstantiator<B>

	    @Instantiated public let leaf: Leaf
	}

	@Instantiable
	public final class B: Instantiable, @unchecked Sendable {
	    public init(anyCBuilder: SendableInstantiator<C>) {
	        self.anyCBuilder = anyCBuilder
	    }

	    @Received public let anyCBuilder: SendableInstantiator<C>
	}

	@Instantiable
	public final class C: Instantiable, @unchecked Sendable {
	    public init(anyABuilder: SendableInstantiator<A>) {
	        self.anyABuilder = anyABuilder
	    }

	    @Received public let anyABuilder: SendableInstantiator<A>
	}

	@Instantiable
	public final class Leaf: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}
	"""#,
	"library-loop-drops-builder-silently": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(mBuilder: SendableInstantiator<M>, hole: SendableErasedInstantiator<(), any V>, other: SendableErasedInstantiator<(), any P>, gone: (any Gone)?) {
	        self.mBuilder = mBuilder
	        self.hole = hole
	        self.other = other
	        self.gone = gone
	    }

	    @Instantiated public let mBuilder: SendableInstantiator<M>

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableErasedInstantiator<(), any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: SendableErasedInstantiator<(), any P>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(fillBuilder: Instantiator<Fill>) {
	        self.fillBuilder = fillBuilder
	    }

	    @Instantiated public let fillBuilder: Instantiator<Fill>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	@Instantiable
	public final class Fill2: Instantiable, P, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"library-loop-leaves-out-builder-argument": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(mBuilder: Instantiator<M>, hole: SendableLazilyInstantiated<any V>, other: ErasedInstantiator<(), any P>) {
	        self.mBuilder = mBuilder
	        self.hole = hole
	        self.other = other
	    }

	    @Instantiated public let mBuilder: Instantiator<M>

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableLazilyInstantiated<any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: ErasedInstantiator<(), any P>
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init(gone: (any Gone)?) {
	        self.gone = gone
	    }

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(fillBuilder: Instantiator<Fill>) {
	        self.fillBuilder = fillBuilder
	    }

	    @Instantiated public let fillBuilder: Instantiator<Fill>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	@Instantiable
	public final class Fill2: Instantiable, P, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"value-lost-after-first-round": #"""
	// module: Loops package: shop
	public protocol V: Sendable { func next() -> S }
	public protocol Gone: Sendable {}
	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(gone: (any Gone)?, hole: any V) {
	        self.gone = gone
	        self.hole = hole
	    }
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: Mid package: shop
	import Loops
	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }
	    @Instantiated public let sBuilder: Instantiator<S>
	}
	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }
	    @Instantiated public let sBuilder: Instantiator<S>
	    public func next() -> S { sBuilder.instantiate() }
	}

	// module: App package: shop
	import Loops
	import Mid
	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(top: Top) {
	        self.top = top
	    }
	    @Instantiated public let top: Top
	}
	"""#,
	"value-lost-after-first-round-sendable": #"""
	// module: Loops package: shop
	public protocol V: Sendable { func next() -> S }
	public protocol Gone: Sendable {}
	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(gone: (any Gone)?, hole: any V) {
	        self.gone = gone
	        self.hole = hole
	    }
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: Mid package: shop
	import Loops
	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(sBuilder: SendableInstantiator<S>) {
	        self.sBuilder = sBuilder
	    }
	    @Instantiated public let sBuilder: SendableInstantiator<S>
	}
	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: SendableInstantiator<S>) {
	        self.sBuilder = sBuilder
	    }
	    @Instantiated public let sBuilder: SendableInstantiator<S>
	    public func next() -> S { sBuilder.instantiate() }
	}

	// module: App package: shop
	import Loops
	import Mid
	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(top: Top) {
	        self.top = top
	    }
	    @Instantiated public let top: Top
	}
	"""#,
	"value-lost-after-first-round-two-entries": #"""
	// module: Loops package: shop
	public protocol V: Sendable { func next() -> S }
	public protocol Gone: Sendable {}
	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(gone: (any Gone)?, hole: any V) {
	        self.gone = gone
	        self.hole = hole
	    }
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: Mid package: shop
	import Loops
	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(s: S, fillBuilder: Instantiator<Fill>) {
	        self.s = s
	        self.fillBuilder = fillBuilder
	    }
	    @Instantiated public let s: S
	    @Instantiated public let fillBuilder: Instantiator<Fill>
	}
	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }
	    @Instantiated public let sBuilder: Instantiator<S>
	    public func next() -> S { sBuilder.instantiate() }
	}

	// module: App package: shop
	import Loops
	import Mid
	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(top: Top) {
	        self.top = top
	    }
	    @Instantiated public let top: Top
	}
	"""#,
	"lazy-made-early-inner-741": #"""
	// module: App package: shop

	@Instantiable
	public final class XRoot: Instantiable, @unchecked Sendable {
	    public init(hub: XHub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: XHub
	}

	@Instantiable
	public final class XHub: Instantiable, @unchecked Sendable {
	    public init(readerBuilder: Instantiator<XReader>, provider: XProvider, panelBuilder: Instantiator<XPanel>) {
	        self.readerBuilder = readerBuilder
	        self.provider = provider
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let readerBuilder: Instantiator<XReader>
	    @Instantiated public let provider: XProvider
	    @Instantiated public let panelBuilder: Instantiator<XPanel>
	}

	@Instantiable
	public final class XReader: Instantiable, @unchecked Sendable {
	    public init(openerBuilder: Instantiator<XOpener>) {
	        self.openerBuilder = openerBuilder
	    }

	    @Instantiated public let openerBuilder: Instantiator<XOpener>
	}

	@Instantiable
	public final class XOpener: Instantiable, @unchecked Sendable {
	    public init(hub: XHub, leaf: SendableLazilyInstantiated<XLeaf>) {
	        self.hub = hub
	        self.leaf = leaf
	    }

	    @Instantiated public let hub: XHub
	    @Instantiated public let leaf: SendableLazilyInstantiated<XLeaf>
	}

	@Instantiable
	public final class XPanel: Instantiable, @unchecked Sendable {
	    public init(leaf: XLeaf?) {
	        self.leaf = leaf
	    }

	    @Received(onlyIfAvailable: true) public let leaf: XLeaf?
	}

	@Instantiable
	public final class XLeaf: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable
	public final class XProvider: Instantiable, @unchecked Sendable {
	    public init(readerBuilder: Instantiator<XReader>, leaf: XLeaf) {
	        self.readerBuilder = readerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let readerBuilder: Instantiator<XReader>
	    @Instantiated public let leaf: XLeaf
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(rootX: LazilyInstantiated<XRoot>, rootXReader: XReader) {
	        self.rootX = rootX
	        self.rootXReader = rootXReader
	    }

	    @Instantiated public let rootX: LazilyInstantiated<XRoot>
	    @Instantiated public let rootXReader: XReader
	}

	// module: Outer package: shop
	import App

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(leaf: XLeaf, rootTop: Root) {
	        self.leaf = leaf
	        self.rootTop = rootTop
	    }

	    @Instantiated public let leaf: XLeaf

	    @Instantiated public let rootTop: Root
	}
	"""#,
	"lazy-made-early-inner-1025": #"""
	// module: App package: shop

	public protocol XLeafP: AnyObject {}

	@Instantiable(fulfillingAdditionalTypes: [XLeafP.self])
	public final class XLeaf: XLeafP, Instantiable {
	    public init(token: XToken) {
	        self.token = token
	    }

	    @Received public let token: XToken
	}

	@Instantiable
	public final class XToken: Instantiable {
	    public init() {
	    }
	}

	public final class XEngine {
	    public init() {}
	}

	@Instantiable
	public final class XA: Instantiable {
	    public init(bBuilder: Instantiator<XB>, leaf: any XLeafP, engine: XEngine) {
	        self.bBuilder = bBuilder
	        self.leaf = leaf
	        self.engine = engine
	    }

	    @Instantiated public let bBuilder: Instantiator<XB>
	    @Received(fulfilledByDependencyNamed: "leaf0", ofType: (any XLeafP).self) public let leaf: any XLeafP
	    @Instantiated public let engine: XEngine
	}

	@Instantiable
	public final class XB: Instantiable {
	    public init(token: XToken, a: XA, leaf: XLeaf, reader: XReader) {
	        self.token = token
	        self.a = a
	        self.leaf = leaf
	        self.reader = reader
	    }

	    @Instantiated public let token: XToken
	    @Instantiated public let a: XA
	    @Instantiated public let leaf: XLeaf
	    @Instantiated public let reader: XReader
	}

	@Instantiable
	public final class XReader: Instantiable {
	    public init(leaf: XLeaf) {
	        self.leaf = leaf
	    }

	    @Received public let leaf: XLeaf
	}

	@Instantiable
	public final class XSecond: Instantiable {
	    public init(leaf: any XLeafP) {
	        self.leaf = leaf
	    }

	    @Received public let leaf: any XLeafP
	}

	@Instantiable
	public final class XRoot: Instantiable {
	    public init(token: XToken, mid: XMid) {
	        self.token = token
	        self.mid = mid
	    }

	    @Instantiated public let token: XToken
	    @Instantiated public let mid: XMid
	}

	@Instantiable
	public final class XMid: Instantiable {
	    public init(a: LazilyInstantiated<XA>, leaf0: LazilyInstantiated<any XLeafP>, second: XSecond) {
	        self.a = a
	        self.leaf0 = leaf0
	        self.second = second
	    }

	    @Instantiated public let a: LazilyInstantiated<XA>
	    @Instantiated public let leaf0: LazilyInstantiated<any XLeafP>
	    @Instantiated public let second: XSecond
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(rootX: LazilyInstantiated<XRoot>, rootXMid: XMid) {
	        self.rootX = rootX
	        self.rootXMid = rootXMid
	    }

	    @Instantiated public let rootX: LazilyInstantiated<XRoot>
	    @Instantiated public let rootXMid: XMid
	}

	// module: Outer package: shop
	import App

	@Instantiable
	extension XEngine: Instantiable {
	    public static func instantiate() -> XEngine { XEngine() }
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(leaf: any XLeafP, token: XToken, rootTop: Root) {
	        self.leaf = leaf
	        self.token = token
	        self.rootTop = rootTop
	    }

	    @Instantiated public let leaf: any XLeafP

	    @Instantiated public let token: XToken

	    @Instantiated public let rootTop: Root
	}
	"""#,
	"lazy-made-early-triples-7944": #"""
	// module: App package: shop

	@Instantiable
	public final class Leaf: Instantiable, @unchecked Sendable {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable
	public final class Token: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}

	public final class AnyA: Sendable {
	    public init(_ value: A) { self.value = value }
	    public let value: A
	}

	@Instantiable
	public final class A: Instantiable, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {
	        self.bBuilder = bBuilder
	        self.cBuilder = cBuilder
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	    @Instantiated public let cBuilder: Instantiator<C>
	}

	@Instantiable
	public final class B: Instantiable, @unchecked Sendable {
	    public init(token: Token, anyABuilder: ErasedInstantiator<(), AnyA>, secondBuilder: Instantiator<Second>) {
	        self.token = token
	        self.anyABuilder = anyABuilder
	        self.secondBuilder = secondBuilder
	    }

	    @Instantiated public let token: Token
	    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>
	    @Instantiated public let secondBuilder: Instantiator<Second>
	}

	@Instantiable
	public final class C: Instantiable, @unchecked Sendable {
	    public init(leaf: LazilyInstantiated<Leaf>, anyABuilder: ErasedInstantiator<(), AnyA>) {
	        self.leaf = leaf
	        self.anyABuilder = anyABuilder
	    }

	    @Instantiated public let leaf: LazilyInstantiated<Leaf>
	    @Instantiated(fulfilledByType: "A", erasedToConcreteExistential: true) public let anyABuilder: ErasedInstantiator<(), AnyA>
	}

	@Instantiable
	public final class Reader: Instantiable, @unchecked Sendable {
	    public init(leaf: Leaf?) {
	        self.leaf = leaf
	    }

	    @Received(onlyIfAvailable: true) public let leaf: Leaf?
	}

	@Instantiable
	public final class Second: Instantiable, @unchecked Sendable {
	    public init(renamed: Leaf?) {
	        self.renamed = renamed
	    }

	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let renamed: Leaf?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(token: Token, midBuilder: Instantiator<Mid>) {
	        self.token = token
	        self.midBuilder = midBuilder
	    }

	    @Instantiated public let token: Token
	    @Instantiated public let midBuilder: Instantiator<Mid>
	}

	@Instantiable
	public final class Mid: Instantiable, @unchecked Sendable {
	    public init(a: SendableLazilyInstantiated<A>, reader: Reader) {
	        self.a = a
	        self.reader = reader
	    }

	    @Instantiated public let a: SendableLazilyInstantiated<A>
	    @Instantiated public let reader: Reader
	}

	// module: Outer package: shop
	import App

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(leaf: Leaf, rootTop: Root) {
	        self.leaf = leaf
	        self.rootTop = rootTop
	    }

	    @Instantiated public let leaf: Leaf

	    @Instantiated public let rootTop: Root
	}
	"""#,
	"filler-loop-below-library": #"""
	// module: Netting package: app

	@Instantiable(generateDependencyTree: true)
	public final class YarrowPlanner: Instantiable, @unchecked Sendable {
	    public init(ravenApiBuilder: ErasedInstantiator<(), any RavenApi>) {
	        self.ravenApiBuilder = ravenApiBuilder
	    }

	    @Instantiated(fulfilledByType: "GranitePresenter") public let ravenApiBuilder: ErasedInstantiator<(), any RavenApi>
	}

	@Instantiable(generateDependencyTree: true)
	public final class ZephyrBadge: Instantiable, @unchecked Sendable {
	    public init(yarrowPlannerBuilder3: Instantiator<YarrowPlanner>) {
	        self.yarrowPlannerBuilder3 = yarrowPlannerBuilder3
	    }

	    @Instantiated public let yarrowPlannerBuilder3: Instantiator<YarrowPlanner>
	}

	public protocol RavenApi: Sendable {}

	// module: App package: app
	import Netting

	@Instantiable(isRoot: true)
	public final class RavenRoot: Instantiable, @unchecked Sendable {
	    public init(zephyrBadgeBuilder: Instantiator<ZephyrBadge>, yarrowPlannerBuilder: SendableInstantiator<YarrowPlanner>) {
	        self.zephyrBadgeBuilder = zephyrBadgeBuilder
	        self.yarrowPlannerBuilder = yarrowPlannerBuilder
	    }

	    @Instantiated public let zephyrBadgeBuilder: Instantiator<ZephyrBadge>

	    @Instantiated public let yarrowPlannerBuilder: SendableInstantiator<YarrowPlanner>
	}

	@Instantiable
	public final class GranitePresenter: Instantiable, RavenApi, @unchecked Sendable {
	    public init(zephyrBadgeBuilder6: Instantiator<ZephyrBadge>) {
	        self.zephyrBadgeBuilder6 = zephyrBadgeBuilder6
	    }

	    @Instantiated public let zephyrBadgeBuilder6: Instantiator<ZephyrBadge>
	}
	"""#,
	"library-builds-type-in-ordinary-tree": #"""
	// module: FuzzApp package: shop

	@Instantiable
	public final class V0: Instantiable {
		public init() {  }
	}

	@Instantiable(generateDependencyTree: true)
	public final class T0: Instantiable {
		public init(t4: T4, t4Builder: Instantiator<T4>) { self.t4 = t4; self.t4Builder = t4Builder }
		@Instantiated let t4: T4
		@Instantiated let t4Builder: Instantiator<T4>
	}

	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, v0: V0) { self.t2Builder = t2Builder; self.v0 = v0 }
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let v0: V0
	}

	@Instantiable
	public final class T2: Instantiable {
		public init(t3Builder: Instantiator<T3>, v0: V0?) { self.t3Builder = t3Builder; self.v0 = v0 }
		@Instantiated let t3Builder: Instantiator<T3>
		@Received(onlyIfAvailable: true) let v0: V0?
	}

	@Instantiable
	public final class T3: Instantiable {
		public init(t4: T4, v0: LazilyInstantiated<V0>) { self.t4 = t4; self.v0 = v0 }
		@Instantiated let t4: T4
		@Instantiated let v0: LazilyInstantiated<V0>
	}

	@Instantiable
	public final class T4: Instantiable {
		public init(t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>) { self.t2Builder = t2Builder; self.t1Builder = t1Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""#,
	"sendable-builder-closes-loop-through-library": #"""
	// module: Lib package: shop
	public protocol V: AnyObject, Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable, Sendable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable, Sendable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable, Sendable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable, Sendable {
	    public init(hole: any V, aBuilder: SendableInstantiator<A>) {
	        self.hole = hole
	        self.aBuilder = aBuilder
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V

	    @Instantiated public let aBuilder: SendableInstantiator<A>
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, Sendable, V {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, Sendable {
	    public init(token: Token, lib: Lib) {
	        self.token = token
	        self.lib = lib
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let lib: Lib
	}
	"""#,
	"library-loop-loses-plain-builder": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(hole: SendableErasedInstantiator<(), any V>, other: ErasedInstantiator<(), any P>, gone: (any Gone)?) {
	        self.hole = hole
	        self.other = other
	        self.gone = gone
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableErasedInstantiator<(), any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: ErasedInstantiator<(), any P>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	public final class AnyS: @unchecked Sendable {
	    public init(_ value: S) { self.value = value }
	    public let value: S
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(fill: Fill, sBuilder: SendableInstantiator<S>) {
	        self.fill = fill
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let fill: Fill

	    @Instantiated public let sBuilder: SendableInstantiator<S>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: ErasedInstantiator<(), AnyS>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated(fulfilledByType: "S", erasedToConcreteExistential: true) public let sBuilder: ErasedInstantiator<(), AnyS>
	}

	@Instantiable
	public final class Fill2: Instantiable, P, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"library-with-loop-of-its-own-passes-up-builder": #"""
	// module: Loops package: shop

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(m: M, hole: SendableErasedInstantiator<(), any V>, gone: (any Gone)?) {
	        self.m = m
	        self.hole = hole
	        self.gone = gone
	    }

	    @Instantiated public let m: M

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableErasedInstantiator<(), any V>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>, gone: (any Gone)?) {
	        self.sBuilder = sBuilder
	        self.gone = gone
	    }

	    @Instantiated public let sBuilder: Instantiator<S>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"library-with-loop-of-its-own-filled-by-library-above": #"""
	// module: Loops package: shop

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(m: M, hole: SendableLazilyInstantiated<any V>, gone: (any Gone)?) {
	        self.m = m
	        self.hole = hole
	        self.gone = gone
	    }

	    @Instantiated public let m: M

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableLazilyInstantiated<any V>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(mLazy: LazilyInstantiated<M>, fill: Fill) {
	        self.mLazy = mLazy
	        self.fill = fill
	    }

	    @Instantiated public let mLazy: LazilyInstantiated<M>

	    @Instantiated public let fill: Fill
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"place-inside-fill-of-both-roots": #"""
	// module: Feature package: Shop
	public protocol Service: Sendable {}
	public protocol Gadget: Sendable {}

	@Instantiable
	public struct Panel: Instantiable, Sendable {
	    public init(service: any Service) {
	        self.service = service
	    }

	    @Instantiated public let service: any Service
	}

	@Instantiable
	public struct Screen: Instantiable, Sendable {
	    public init(id: Int, panel: Panel) {
	        self.id = id
	        self.panel = panel
	    }

	    @Forwarded public let id: Int
	    @Instantiated public let panel: Panel
	}

	@Instantiable(generateDependencyTree: true)
	public struct Inner: Instantiable {
	    public init(panel: Panel, screenBuilder: Instantiator<Screen>) {
	        self.panel = panel
	        self.screenBuilder = screenBuilder
	    }

	    @Instantiated public let panel: Panel
	    @Instantiated public let screenBuilder: Instantiator<Screen>
	}

	// module: Middle package: Other
	import Feature

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Service.self])
	public struct SeamService: Instantiable, Service, Sendable {
	    public init(gadget: any Gadget) {
	        self.gadget = gadget
	    }

	    @Instantiated public let gadget: any Gadget
	}

	import Feature

	@Instantiable(generateDependencyTree: true)
	public struct Outer: Instantiable {
	    public init(inner: Inner) {
	        self.inner = inner
	    }

	    @Instantiated public let inner: Inner
	}

	// module: App package: Other
	import Feature
	import Middle

	@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
	public struct LiveGadget: Instantiable, Gadget, Sendable {
	    public init() {}
	}

	import Feature
	import Middle

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(outer: Outer) {
	        self.outer = outer
	    }

	    @Instantiated public let outer: Outer
	}
	"""#,
	"erased-rename-of-lazy-value": #"""
	// module: Library package: shop
	public protocol P: AnyObject, Sendable {}
	public protocol Q: AnyObject, Sendable {}
	public final class Given: Sendable, P { public init() {} }
	public final class AnyP: P { public let inner: any P; public init(_ inner: any P) { self.inner = inner } }
	@Instantiable public final class Thing: Instantiable, P, Sendable { public init() {} }
	@Instantiable(fulfillingAdditionalTypes: [P.self]) public final class Impl: Instantiable, P, Sendable { public init() {} }
	@Instantiable(fulfillingAdditionalTypes: [(P & Q).self]) public final class Both: Instantiable, P, Q, Sendable { public init() {} }
	@Instantiable public final class Leaf: Instantiable {
	  public init(x: AnyP?) { self.x = x }
	  @Received public let x: AnyP?
	}
	@Instantiable public final class Subject: Instantiable {
	  public init(x: AnyP?, leafBuilder: Instantiator<Leaf>) { self.x = x; self.leafBuilder = leafBuilder }
	  @Received(fulfilledByDependencyNamed: "x", ofType: AnyP.self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let x: AnyP?
	  @Instantiated public let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable(generateDependencyTree: true) public final class Page: Instantiable {
	  public init(x: LazilyInstantiated<AnyP>, subjectBuilder: Instantiator<Subject>) { self.x = x; self.subjectBuilder = subjectBuilder }
	  @Instantiated(fulfilledByType: "Impl", erasedToConcreteExistential: true) public let x: LazilyInstantiated<AnyP>
	  @Instantiated public let subjectBuilder: Instantiator<Subject>
	}

	// module: App package: shop
	import Library
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	  public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
	  @Instantiated public let pageBuilder: Instantiator<Page>
	}
	"""#,
	"loop-reads-its-own-builder-renamed": #"""
	// module: App package: shop
	import SafeDI

	public final class AnyB {
	    public init(_ value: B) { self.value = value }
	    public let value: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(anyBBuilder: ErasedInstantiator<(), AnyB>, reader: Reader) {
	        self.anyBBuilder = anyBBuilder
	        self.reader = reader
	    }

	    @Instantiated(fulfilledByType: "B", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), AnyB>
	    @Instantiated public let reader: Reader
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(renamed: A?) {
	        self.renamed = renamed
	    }

	    @Received(fulfilledByDependencyNamed: "a", ofType: A.self, onlyIfAvailable: true) public let renamed: A?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(midBuilder: Instantiator<Mid>) {
	        self.midBuilder = midBuilder
	    }

	    @Instantiated public let midBuilder: Instantiator<Mid>
	}

	@Instantiable
	public final class Mid: Instantiable {
	    public init(a: LazilyInstantiated<A>, otherBuilder: Instantiator<A>) {
	        self.a = a
	        self.otherBuilder = otherBuilder
	    }

	    @Instantiated public let a: LazilyInstantiated<A>
	    @Instantiated public let otherBuilder: Instantiator<A>
	}
	"""#,
	"module-loop-around-library-loop": #"""
	// module: Support package: app

	@Instantiable
	public final class VesperService: Instantiable, @unchecked Sendable {
	    public init(vesperServiceBuilder: Instantiator<VesperService>, acornServiceBuilder: Instantiator<AcornService>) {
	        self.vesperServiceBuilder = vesperServiceBuilder
	        self.acornServiceBuilder = acornServiceBuilder
	    }

	    @Instantiated public let vesperServiceBuilder: Instantiator<VesperService>

	    @Instantiated public let acornServiceBuilder: Instantiator<AcornService>
	}

	@Instantiable(generateDependencyTree: true)
	public final class AcornService: Instantiable, @unchecked Sendable {
	    public init(timberPlanner: AnyGlaciering) {
	        self.timberPlanner = timberPlanner
	    }

	    @Instantiated(fulfilledByType: "TimberPlanner", erasedToConcreteExistential: true) public let timberPlanner: AnyGlaciering
	}

	public final class AnyGlaciering: @unchecked Sendable { public init(_ value: any Sendable) { self.value = value }
	    public let value: any Sendable }

	// module: App package: app
	import Support

	@Instantiable(isRoot: true)
	public final class PebbleApp: Instantiable, @unchecked Sendable {
	    public init(timberPlannerBuilder: Instantiator<TimberPlanner>) {
	        self.timberPlannerBuilder = timberPlannerBuilder
	    }

	    @Instantiated public let timberPlannerBuilder: Instantiator<TimberPlanner>
	}

	@Instantiable
	public final class TimberPlanner: Instantiable, @unchecked Sendable {
	    public init(vesperServiceBuilder: Instantiator<VesperService>) {
	        self.vesperServiceBuilder = vesperServiceBuilder
	    }

	    @Instantiated public let vesperServiceBuilder: Instantiator<VesperService>
	}
	"""#,
	"open-values-by-name-in-module-loop": #"""
	// module: Part4 package: app

	@Instantiable(generateDependencyTree: true)
	public final class N003YMid: Instantiable, @unchecked Sendable {
	    public init(a: any N010YAP, b: any N006YBP) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: any N010YAP

	    @Instantiated public let b: any N006YBP
	}

	public protocol N010YAP: Sendable {}
	public protocol N006YBP: Sendable {}

	// module: App package: app
	import Part4

	@Instantiable(fulfillingAdditionalTypes: [N010YAP.self])
	public final class N011YA: Instantiable, N010YAP, @unchecked Sendable {
	    public init(anyBBuilder: SendableInstantiator<N007YB>) {
	        self.anyBBuilder = anyBBuilder
	    }

	    @Instantiated public let anyBBuilder: SendableInstantiator<N007YB>
	}

	@Instantiable(fulfillingAdditionalTypes: [N006YBP.self])
	public final class N007YB: Instantiable, N006YBP, @unchecked Sendable {
	    public init(a: N011YA, engine: N004YEngine) {
	        self.a = a
	        self.engine = engine
	    }

	    @Instantiated public let a: N011YA

	    @Instantiated public let engine: N004YEngine
	}

	@Instantiable(generateDependencyTree: true)
	public final class N021Root: Instantiable, @unchecked Sendable {
	    public init(midBuilder: Instantiator<N003YMid>) {
	        self.midBuilder = midBuilder
	    }

	    @Instantiated public let midBuilder: Instantiator<N003YMid>
	}

	public struct N004YEngine: Sendable { public init() {} }

	// module: Shop package: app
	import App

	@Instantiable
	extension N004YEngine: Instantiable {
	    public static func instantiate() -> N004YEngine {
	        N004YEngine()
	    }
	}

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable, @unchecked Sendable {
	    public init(library: N021Root) {
	        self.library = library
	    }

	    @Instantiated public let library: N021Root
	}
	"""#,
	"one-type-fills-two-places-in-loop": #"""
	// module: Part4 package: app

	@Instantiable(generateDependencyTree: true)
	public final class XMid: Instantiable, @unchecked Sendable {
	    public init(anyBBuilder: ErasedInstantiator<(), XAnyB>, b: any XBP) {
	        self.anyBBuilder = anyBBuilder
	        self.b = b
	    }

	    @Instantiated(fulfilledByType: "XB", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), XAnyB>

	    @Instantiated public let b: any XBP
	}

	public protocol XBP: Sendable {}
	public final class XAnyB: @unchecked Sendable { public init(_ value: any Sendable) { self.value = value }
	    public let value: any Sendable }

	// module: App package: app
	import Part4

	@Instantiable
	public final class XA: Instantiable, @unchecked Sendable {
	    public init(anyBBuilder: ErasedInstantiator<(), XAnyB>) {
	        self.anyBBuilder = anyBBuilder
	    }

	    @Instantiated(fulfilledByType: "XB", erasedToConcreteExistential: true) public let anyBBuilder: ErasedInstantiator<(), XAnyB>
	}

	@Instantiable(fulfillingAdditionalTypes: [XBP.self])
	public final class XB: Instantiable, XBP, @unchecked Sendable {
	    public init(anyABuilder: Instantiator<XA>) {
	        self.anyABuilder = anyABuilder
	    }

	    @Instantiated public let anyABuilder: Instantiator<XA>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(midBuilder: Instantiator<XMid>) {
	        self.midBuilder = midBuilder
	    }

	    @Instantiated public let midBuilder: Instantiator<XMid>
	}
	"""#,
	"place-inside-fill-reads-outer-value": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid package: shop
	import Lib

	public protocol Badge {}

	@Instantiable(generateDependencyTree: true)
	public struct Outer: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
	    @Instantiated public let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(badge: any Badge) { self.badge = badge;  }
	    @Instantiated(fulfilledByType: "DefaultBadge") public let badge: any Badge

	}

	// module: App package: shop
	import Lib
	import Mid

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(outer: Outer, user: User) { self.outer = outer; self.user = user }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer
	}

	@Instantiable
	public struct DefaultBadge: Instantiable, Badge {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"fill-built-before-lazy-loop-mate": #"""
	// module: Feature package: shop

	public protocol Engine: AnyObject {}

	@Instantiable
	public final class A: Instantiable {
	    public init(cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {
	        self.cBuilder = cBuilder
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let cBuilder: Instantiator<C>
	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(engine: any Engine, a: LazilyInstantiated<A>) {
	        self.engine = engine
	        self.a = a
	    }

	    @Instantiated public let engine: any Engine
	    @Instantiated public let a: LazilyInstantiated<A>
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(a: LazilyInstantiated<A>) {
	        self.a = a
	    }

	    @Instantiated public let a: LazilyInstantiated<A>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}

	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Engine.self])
	public final class LiveEngine: Engine, Instantiable {
	    public init(a: LazilyInstantiated<A>) {
	        self.a = a
	    }

	    @Received public let a: LazilyInstantiated<A>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated public let screen: Screen
	}
	"""#,
	"wrapper-read-only-if-available": #"""
	// module: App package: apppackage
	import SafeDI

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }
	    @Instantiated let hub: Hub
	}
	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }
	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated let providerBuilder: Instantiator<Provider>
	}
	@Instantiable
	public final class Provider: Instantiable {
	    public init(leaf: Leaf, reader: Reader) {
	        self.leaf = leaf
	        self.reader = reader
	    }
	    @Instantiated let leaf: Leaf
	    @Instantiated let reader: Reader
	}
	@Instantiable
	public final class Reader: Instantiable {
	    public init(opener: Opener, leaf: Leaf?) {
	        self.opener = opener
	        self.leaf = leaf
	    }
	    @Instantiated let opener: Opener
	    @Received(onlyIfAvailable: true) let leaf: Leaf?
	}
	@Instantiable
	public final class Opener: Instantiable {
	    public init(leaf: LazilyInstantiated<Leaf>, hubBuilder: Instantiator<Hub>) {
	        self.leaf = leaf
	        self.hubBuilder = hubBuilder
	    }
	    @Instantiated let leaf: LazilyInstantiated<Leaf>
	    @Instantiated let hubBuilder: Instantiator<Hub>
	}
	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}
	"""#,
	"loop-type-forwards-its-own-value": #"""
	// module: Middle package: shop

	public protocol Service: Sendable {}
	public typealias Refresh = @Sendable () -> Void

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    init(service: any Service) {
	        self.service = service
	    }

	    @Instantiated public let service: any Service
	}

	// module: App package: shop
	import Middle

	@Instantiable(fulfillingAdditionalTypes: [Service.self])
	public final class LocalService: Instantiable, Service, @unchecked Sendable {
	    public init(onRefresh: @escaping Refresh) {
	        self.onRefresh = onRefresh
	    }

	    @Received public let onRefresh: Refresh
	}

	@Instantiable
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(onRefresh: @escaping Refresh, row: Row) {
	        self.onRefresh = onRefresh
	        self.row = row
	    }

	    @Forwarded public let onRefresh: Refresh
	    @Instantiated public let row: Row
	}

	@Instantiable
	public final class Row: Instantiable, @unchecked Sendable {
	    public init(cellBuilder: Instantiator<Cell>) {
	        self.cellBuilder = cellBuilder
	    }

	    @Instantiated public let cellBuilder: Instantiator<Cell>
	}

	@Instantiable
	public final class Cell: Instantiable, @unchecked Sendable {
	    public init(home: Home, dialogBuilder: Instantiator<Dialog>) {
	        self.home = home
	        self.dialogBuilder = dialogBuilder
	    }

	    @Instantiated public let home: Home
	    @Instantiated public let dialogBuilder: Instantiator<Dialog>
	}

	@Instantiable
	public final class Dialog: Instantiable, @unchecked Sendable {
	    public init(onRefresh: @escaping Refresh, cellBuilder: Instantiator<Cell>) {
	        self.onRefresh = onRefresh
	        self.cellBuilder = cellBuilder
	    }

	    @Forwarded public let onRefresh: Refresh
	    @Instantiated public let cellBuilder: Instantiator<Cell>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(panelBuilder: Instantiator<Panel>) {
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let panelBuilder: Instantiator<Panel>
	}
	"""#,
	"two-builders-of-one-loop": #"""
	// module: App package: shop

	public struct Engine: Sendable { public init() {} }

	@Instantiable
	public final class A: Instantiable, @unchecked Sendable {
	    public init(firstBuilder: Instantiator<A>, secondBuilder: Instantiator<A>, engine: Engine) {
	        self.firstBuilder = firstBuilder
	        self.secondBuilder = secondBuilder
	        self.engine = engine
	    }

	    @Instantiated public let firstBuilder: Instantiator<A>
	    @Instantiated public let secondBuilder: Instantiator<A>
	    @Instantiated public let engine: Engine
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) { self.a = a }

	    @Instantiated public let a: A
	}

	// module: Shop package: shop
	import App

	@Instantiable
	extension Engine: Instantiable {
	    public static func instantiate() -> Engine {
	        Engine()
	    }
	}

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable, @unchecked Sendable {
	    public init(library: Root) {
	        self.library = library
	    }

	    @Instantiated public let library: Root
	}
	"""#,
	"sendable-place-keeps-first-value": #"""
	// module: Lib package: shop
	public struct User: Sendable, Equatable { public let id: Int; public init(id: Int) { self.id = id } }
	public protocol Api: Sendable {}
	@Instantiable
	public final class Vault: Instantiable, @unchecked Sendable {
	    public init(ledgerBuilder: Instantiator<Ledger>) {
	        self.ledgerBuilder = ledgerBuilder
	    }
	    @Instantiated public let ledgerBuilder: Instantiator<Ledger>
	}
	@Instantiable(generateDependencyTree: true)
	public final class Ledger: Instantiable, @unchecked Sendable {
	    public init(apiBuilder: SendableErasedInstantiator<(), any Api>, user: User) {
	        self.apiBuilder = apiBuilder
	        self.user = user
	    }
	    @Instantiated(fulfilledByType: "Store") public let apiBuilder: SendableErasedInstantiator<(), any Api>
	    @Forwarded public let user: User
	}

	// module: App package: shop
	import Lib
	@Instantiable
	public final class Store: Instantiable, Api, @unchecked Sendable {
	    public init(gatewayBuilder: Instantiator<Gateway>, vault: Vault) {
	        self.gatewayBuilder = gatewayBuilder
	        self.vault = vault
	    }
	    @Instantiated public let gatewayBuilder: Instantiator<Gateway>
	    @Instantiated public let vault: Vault
	}
	@Instantiable
	public final class Gateway: Instantiable, @unchecked Sendable {
	    public init(user: User?) {
	        self.user = user
	    }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(storeBuilder: Instantiator<Store>) {
	        self.storeBuilder = storeBuilder
	    }
	    @Instantiated public let storeBuilder: Instantiator<Store>
	}
	"""#,
	"wrapping-rename-of-lazy-value": #"""
	// module: App package: shop
	public protocol P: AnyObject, Sendable {}
	public protocol Q: AnyObject, Sendable {}
	public final class Given: Sendable, P { public init() {} }
	public final class AnyP: P { public let inner: any P; public init(_ inner: any P) { self.inner = inner } }
	@Instantiable public final class Thing: Instantiable, P, Sendable { public init() {} }
	@Instantiable(fulfillingAdditionalTypes: [P.self]) public final class Impl: Instantiable, P, Sendable { public init() {} }
	@Instantiable(fulfillingAdditionalTypes: [(P & Q).self]) public final class Both: Instantiable, P, Q, Sendable { public init() {} }
	@Instantiable public final class Leaf: Instantiable {
	  public init(x: AnyP?) { self.x = x }
	  @Received public let x: AnyP?
	}
	@Instantiable public final class Subject: Instantiable {
	  public init(x: AnyP?, leafBuilder: Instantiator<Leaf>) { self.x = x; self.leafBuilder = leafBuilder }
	  @Received(fulfilledByDependencyNamed: "x", ofType: AnyP.self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let x: AnyP?
	  @Instantiated public let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Page: Instantiable {
	  public init(x: LazilyInstantiated<AnyP>, subjectBuilder: Instantiator<Subject>) { self.x = x; self.subjectBuilder = subjectBuilder }
	  @Instantiated(fulfilledByType: "Impl", erasedToConcreteExistential: true) public let x: LazilyInstantiated<AnyP>
	  @Instantiated public let subjectBuilder: Instantiator<Subject>
	}
	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	  public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
	  @Instantiated public let pageBuilder: Instantiator<Page>
	}
	"""#,
	"renamed-only-if-available-value": #"""
	// module: App package: shop

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(config: Config, host: Host) { self.config = config; self.host = host }
	    @Instantiated public let config: Config
	    @Instantiated public let host: Host
	}

	@Instantiable
	public final class Config: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Host: Instantiable {
	    public init(config: Config, hub: Hub, hubBuilder: Instantiator<Hub>) { self.config = config; self.hub = hub; self.hubBuilder = hubBuilder }
	    @Received public let config: Config
	    @Instantiated public let hub: Hub
	    @Instantiated public let hubBuilder: Instantiator<Hub>
	}

	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>, renamedReaderBuilder: Instantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated public let providerBuilder: Instantiator<Provider>
	    @Instantiated public let renamedReaderBuilder: Instantiator<RenamedReader>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
	    @Instantiated public let openerBuilder: Instantiator<Opener>
	    @Received(onlyIfAvailable: true) public let leaf: Leaf?
	}

	@Instantiable
	public final class Opener: Instantiable {
	    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
	    @Instantiated public let hub: Hub
	    @Instantiated public let leaf: LazilyInstantiated<Leaf>
	}

	@Instantiable
	public final class RenamedReader: Instantiable {
	    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
	    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) public let currentLeaf: Leaf?
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Provider: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated(onlyIfAvailable: true) public let leaf: Leaf?
	}
	"""#,
	"library-receives-its-own-builder-renamed": #"""
	// module: App package: shop

	@Instantiable(isRoot: true)
	public final class Root2: Instantiable, Sendable {
		public init(t1Builder: SendableInstantiator<T1>, t0Builder: SendableInstantiator<T1>) {
			self.t1Builder = t1Builder
			self.t0Builder = t0Builder
		}

		@Instantiated let t1Builder: SendableInstantiator<T1>
		@Instantiated let t0Builder: SendableInstantiator<T1>
	}

	@Instantiable(generateDependencyTree: true)
	public final class T0: Instantiable, T0Protocol {
		public init(t0BuilderAlias: SendableInstantiator<T0>?, t3: T3) {
			self.t0BuilderAlias = t0BuilderAlias
			self.t3 = t3
		}

		@Received(fulfilledByDependencyNamed: "t0Builder", ofType: SendableInstantiator<T0>.self, onlyIfAvailable: true) let t0BuilderAlias: SendableInstantiator<T0>?
		@Received let t3: T3
	}

	public protocol T0Protocol: AnyObject, Sendable {}

	public final class AnyT0: Sendable {
		public init(_ value: T0) {
			self.value = value
		}

		public let value: T0
	}

	#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)

	@Instantiable
	public final class T1: Instantiable, T1Protocol {
		public init(t3: T3, t1Builder: SendableInstantiator<T1>, t0Builder: SendableInstantiator<T0>) {
			self.t3 = t3
			self.t1Builder = t1Builder
			self.t0Builder = t0Builder
		}

		@Forwarded let t3: T3
		@Instantiated let t1Builder: SendableInstantiator<T1>
		@Instantiated let t0Builder: SendableInstantiator<T0>
	}

	public protocol T1Protocol: AnyObject, Sendable {}

	public final class AnyT1: Sendable {
		public init(_ value: T1) {
			self.value = value
		}

		public let value: T1
	}

	@Instantiable
	public final class T3: Instantiable, T3Protocol {
		public init() {
		}

	}

	public protocol T3Protocol: AnyObject, Sendable {}

	public final class AnyT3: Sendable {
		public init(_ value: T3) {
			self.value = value
		}

		public let value: T3
	}
	"""#,
	"second-round-through-library-builder": #"""
	// module: Lib package: shop

	public protocol Editor {}

	@Instantiable(generateDependencyTree: true)
	public final class Planner: Instantiable {
	    public init(editorBuilder: ErasedInstantiator<(), any Editor>) {
	        self.editorBuilder = editorBuilder
	    }

	    @Instantiated(fulfilledByType: "LiveEditor") public let editorBuilder: ErasedInstantiator<(), any Editor>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Engine: Instantiable {
	    public init(identifier: String, count: Int, planner: Instantiator<Planner>) {
	        self.identifier = identifier
	        self.count = count
	        self.planner = planner
	    }

	    @Forwarded public let identifier: String

	    @Forwarded public let count: Int

	    @Instantiated public let planner: Instantiator<Planner>
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class LiveEditor: Instantiable, Editor {
	    public init(identifier: String?, count: Int?, engineBuilder: Instantiator<Engine>) {
	        self.identifier = identifier
	        self.count = count
	        self.engineBuilder = engineBuilder
	    }

	    @Received(onlyIfAvailable: true) public let identifier: String?

	    @Received(onlyIfAvailable: true) public let count: Int?

	    @Instantiated public let engineBuilder: Instantiator<Engine>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(engineBuilder: SendableInstantiator<Engine>) {
	        self.engineBuilder = engineBuilder
	    }

	    @Instantiated public let engineBuilder: SendableInstantiator<Engine>
	}
	"""#,
	"second-round-through-lazy-library": #"""
	// module: Lib package: shop

	public protocol Editor {}

	@Instantiable(generateDependencyTree: true)
	public final class Planner: Instantiable {
	    public init(ledgerBuilder: Instantiator<Ledger>) {
	        self.ledgerBuilder = ledgerBuilder
	    }

	    @Instantiated public let ledgerBuilder: Instantiator<Ledger>
	}

	@Instantiable
	public final class Ledger: Instantiable {
	    public init(editorBuilder: ErasedInstantiator<(), any Editor>) {
	        self.editorBuilder = editorBuilder
	    }

	    @Instantiated(fulfilledByType: "LiveEditor") public let editorBuilder: ErasedInstantiator<(), any Editor>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Engine: Instantiable {
	    public init(identifier: String, count: Int, planner: LazilyInstantiated<Planner>) {
	        self.identifier = identifier
	        self.count = count
	        self.planner = planner
	    }

	    @Forwarded public let identifier: String

	    @Forwarded public let count: Int

	    @Instantiated public let planner: LazilyInstantiated<Planner>
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class LiveEditor: Instantiable, Editor {
	    public init(identifier: String?, count: Int?, engineBuilder: Instantiator<Engine>) {
	        self.identifier = identifier
	        self.count = count
	        self.engineBuilder = engineBuilder
	    }

	    @Received(onlyIfAvailable: true) public let identifier: String?

	    @Received(onlyIfAvailable: true) public let count: Int?

	    @Instantiated public let engineBuilder: Instantiator<Engine>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(engineBuilder: SendableInstantiator<Engine>) {
	        self.engineBuilder = engineBuilder
	    }

	    @Instantiated public let engineBuilder: SendableInstantiator<Engine>
	}
	"""#,
	"second-round-through-stored-library": #"""
	// module: Lib package: shop

	public protocol Editor {}

	@Instantiable(generateDependencyTree: true)
	public final class Planner: Instantiable {
	    public init(editorBuilder: ErasedInstantiator<(), any Editor>) {
	        self.editorBuilder = editorBuilder
	    }

	    @Instantiated(fulfilledByType: "LiveEditor") public let editorBuilder: ErasedInstantiator<(), any Editor>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Engine: Instantiable {
	    public init(identifier: String, count: Int, planner: Planner) {
	        self.identifier = identifier
	        self.count = count
	        self.planner = planner
	    }

	    @Forwarded public let identifier: String

	    @Forwarded public let count: Int

	    @Instantiated public let planner: Planner
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class LiveEditor: Instantiable, Editor {
	    public init(identifier: String?, count: Int?, engineBuilder: Instantiator<Engine>) {
	        self.identifier = identifier
	        self.count = count
	        self.engineBuilder = engineBuilder
	    }

	    @Received(onlyIfAvailable: true) public let identifier: String?

	    @Received(onlyIfAvailable: true) public let count: Int?

	    @Instantiated public let engineBuilder: Instantiator<Engine>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(engineBuilder: SendableInstantiator<Engine>) {
	        self.engineBuilder = engineBuilder
	    }

	    @Instantiated public let engineBuilder: SendableInstantiator<Engine>
	}
	"""#,
	"sendable-builder-above-value-not-sendable": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable
	public final class Draft: Instantiable { public init() {}
	    public var text = "" }

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, draft: Draft, sectionBuilder: SendableInstantiator<Section>) { self.user = user; self.draft = draft; self.sectionBuilder = sectionBuilder }
	    @Forwarded public let user: User
	    @Instantiated public let draft: Draft
	    @Instantiated public let sectionBuilder: SendableInstantiator<Section>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Outer0: Instantiable {
	    public init(draft2: Draft, opened: Instantiator<Screen>) { self.draft2 = draft2; self.opened = opened }
	    @Instantiated public let draft2: Draft
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: App package: shop
	import Lib
	import Mid0

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(outer: Outer0) { self.outer = outer }
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init() {}
	}
	"""#,
	"sendable-builder-above-ten-values": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable
	public final class Draft: Instantiable { public init() {}
	    public var text = "" }

	@Instantiable
	public final class V0: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V1: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V2: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V3: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V4: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V5: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V6: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V7: Instantiable, Sendable { public init() {} }

	@Instantiable
	public final class V8: Instantiable, Sendable { public init() {} }

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, sectionBuilder: SendableInstantiator<Section>) { self.user = user; self.sectionBuilder = sectionBuilder }
	    @Forwarded public let user: User
	    @Instantiated public let sectionBuilder: SendableInstantiator<Section>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public final class Outer0: Instantiable {
	    public init(draft: Draft, v0: V0, v1: V1, v2: V2, v3: V3, v4: V4, v5: V5, v6: V6, v7: V7, v8: V8, opened: Instantiator<Screen>) { self.draft = draft; self.v0 = v0; self.v1 = v1; self.v2 = v2; self.v3 = v3; self.v4 = v4; self.v5 = v5; self.v6 = v6; self.v7 = v7; self.v8 = v8; self.opened = opened }
	    @Instantiated public let draft: Draft
	    @Instantiated public let v0: V0
	    @Instantiated public let v1: V1
	    @Instantiated public let v2: V2
	    @Instantiated public let v3: V3
	    @Instantiated public let v4: V4
	    @Instantiated public let v5: V5
	    @Instantiated public let v6: V6
	    @Instantiated public let v7: V7
	    @Instantiated public let v8: V8
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: App package: shop
	import Lib
	import Mid0

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(outer: Outer0) { self.outer = outer }
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init() {  }

	}
	"""#,
	"lazy-value-crosses-plain-builder": #"""
	// module: Lib package: shop
	nonisolated(unsafe) public var log: [String] = []
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable
	public final class Cache: Instantiable, Sendable { public init() { log.append("Cache") } }

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, cache: LazilyInstantiated<Cache>, childBuilder: Instantiator<Child>) { self.user = user; self.cache = cache; self.childBuilder = childBuilder; log.append("Screen") }
	    @Forwarded public let user: User
	    @Instantiated public let cache: LazilyInstantiated<Cache>
	    @Instantiated public let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(detail: any Detail) { self.detail = detail; log.append("Child") }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: App package: shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
	    @Instantiated public let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(cache: Cache) { self.cache = cache; log.append("DefaultDetail") }
	    @Received public let cache: Cache
	}
	"""#,
	"sendable-lazy-value-crosses-plain-builder": #"""
	// module: Lib package: shop
	nonisolated(unsafe) public var log: [String] = []
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable
	public final class Cache: Instantiable, Sendable { public init() { log.append("Cache") } }

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, cache: SendableLazilyInstantiated<Cache>, childBuilder: Instantiator<Child>) { self.user = user; self.cache = cache; self.childBuilder = childBuilder; log.append("Screen") }
	    @Forwarded public let user: User
	    @Instantiated public let cache: SendableLazilyInstantiated<Cache>
	    @Instantiated public let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(detail: any Detail) { self.detail = detail; log.append("Child") }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: App package: shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
	    @Instantiated public let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(cache: Cache) { self.cache = cache; log.append("DefaultDetail") }
	    @Received public let cache: Cache
	}
	"""#,
	"inner-place-t1-n0-ifAvailable-forwarded-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: App package: shop
	import Lib
	import Mid0

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(user: User, outer: Outer0) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n0-ifAvailable-none-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: App package: shop
	import Lib
	import Mid0

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(outer: Outer0) { self.outer = outer }

	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n0-required-forwarded-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: App package: shop
	import Lib
	import Mid0

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(user: User, outer: Outer0) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n0-ifAvailable-forwarded-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	@Instantiable(generateDependencyTree: true)
	public struct Outer1: Instantiable {
	    public init(opened: Outer0) { self.opened = opened }
	    @Instantiated public let opened: Outer0
	}

	// module: App package: shop
	import Lib
	import Mid0
	import Mid1

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(user: User, outer: Outer1) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer1
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n0-ifAvailable-none-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	@Instantiable(generateDependencyTree: true)
	public struct Outer1: Instantiable {
	    public init(opened: Outer0) { self.opened = opened }
	    @Instantiated public let opened: Outer0
	}

	// module: App package: shop
	import Lib
	import Mid0
	import Mid1

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(outer: Outer1) { self.outer = outer }

	    @Instantiated public let outer: Outer1
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n0-required-forwarded-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	@Instantiable(generateDependencyTree: true)
	public struct Outer1: Instantiable {
	    public init(opened: Outer0) { self.opened = opened }
	    @Instantiated public let opened: Outer0
	}

	// module: App package: shop
	import Lib
	import Mid0
	import Mid1

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(user: User, outer: Outer1) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer1
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n0-ifAvailable-forwarded-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	@Instantiable(generateDependencyTree: true)
	public struct Outer1: Instantiable {
	    public init(opened: Outer0) { self.opened = opened }
	    @Instantiated public let opened: Outer0
	}

	// module: Mid2 package: shop
	import Lib
	import Mid0
	import Mid1

	@Instantiable(generateDependencyTree: true)
	public struct Outer2: Instantiable {
	    public init(opened: Outer1) { self.opened = opened }
	    @Instantiated public let opened: Outer1
	}

	// module: App package: shop
	import Lib
	import Mid0
	import Mid1
	import Mid2

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(user: User, outer: Outer2) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer2
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n0-ifAvailable-none-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	@Instantiable(generateDependencyTree: true)
	public struct Outer1: Instantiable {
	    public init(opened: Outer0) { self.opened = opened }
	    @Instantiated public let opened: Outer0
	}

	// module: Mid2 package: shop
	import Lib
	import Mid0
	import Mid1

	@Instantiable(generateDependencyTree: true)
	public struct Outer2: Instantiable {
	    public init(opened: Outer1) { self.opened = opened }
	    @Instantiated public let opened: Outer1
	}

	// module: App package: shop
	import Lib
	import Mid0
	import Mid1
	import Mid2

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(outer: Outer2) { self.outer = outer }

	    @Instantiated public let outer: Outer2
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n0-required-forwarded-plain": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: Mid0 package: shop
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	@Instantiable(generateDependencyTree: true)
	public struct Outer1: Instantiable {
	    public init(opened: Outer0) { self.opened = opened }
	    @Instantiated public let opened: Outer0
	}

	// module: Mid2 package: shop
	import Lib
	import Mid0
	import Mid1

	@Instantiable(generateDependencyTree: true)
	public struct Outer2: Instantiable {
	    public init(opened: Outer1) { self.opened = opened }
	    @Instantiated public let opened: Outer1
	}

	// module: App package: shop
	import Lib
	import Mid0
	import Mid1
	import Mid2

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
	    @Instantiated public let shellBuilder: Instantiator<Shell>
	}

	@Instantiable
	public struct Shell: Instantiable {
	    public init(user: User, outer: Outer2) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer2
	}

	@Instantiable
	public struct DefaultDetail: Instantiable, Detail {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"lazy-loop-below-forwarded-leaf": #"""
	// module: App package: shop
	@Instantiable
	public final class Leaf: Instantiable, @unchecked Sendable {
	    public init(aBuilder: Instantiator<A>, token: Token) {
	        self.aBuilder = aBuilder
	        self.token = token
	    }

	    @Instantiated public let aBuilder: Instantiator<A>
	    @Received public let token: Token
	}

	@Instantiable
	public final class Token: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}

	public final class Engine: Sendable {
	    public init() {}
	}

	@Instantiable
	public final class A: Instantiable, @unchecked Sendable {
	    public init(b: SendableLazilyInstantiated<B>, leaf: Leaf, engine: Engine) {
	        self.b = b
	        self.leaf = leaf
	        self.engine = engine
	    }

	    @Instantiated public let b: SendableLazilyInstantiated<B>
	    @Forwarded public let leaf: Leaf
	    @Instantiated public let engine: Engine
	}

	@Instantiable
	public final class B: Instantiable, @unchecked Sendable {
	    public init(token: Token, c: SendableLazilyInstantiated<C>, leaf: Leaf) {
	        self.token = token
	        self.c = c
	        self.leaf = leaf
	    }

	    @Instantiated public let token: Token
	    @Instantiated public let c: SendableLazilyInstantiated<C>
	    @Received public let leaf: Leaf
	}

	@Instantiable
	public final class C: Instantiable, @unchecked Sendable {
	    public init(aBuilder: SendableInstantiator<A>) {
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let aBuilder: SendableInstantiator<A>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(token: Token, mid: Mid) {
	        self.token = token
	        self.mid = mid
	    }

	    @Instantiated public let token: Token
	    @Instantiated public let mid: Mid
	}

	@Instantiable
	public final class Mid: Instantiable, @unchecked Sendable {
	    public init(aBuilder: Instantiator<A>) {
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	// module: Shop package: shop
	import App

	@Instantiable
	extension Engine: Instantiable {
	    public static func instantiate() -> Engine {
	        Engine()
	    }
	}

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable, @unchecked Sendable {
	    public init(library: Root) {
	        self.library = library
	    }

	    @Instantiated public let library: Root
	}
	"""#,
	"loop-label-spelled-two-ways": #"""
	// module: App package: shop

	public protocol ModelP {}
	public protocol Engine {}

	@Instantiable
	public final class Hloop: Instantiable {
	    public init(model: ModelP) {
	        self.model = model
	    }

	    @Instantiated let model: ModelP
	}

	@Instantiable(fulfillingAdditionalTypes: [ModelP.self])
	public final class Model: Instantiable, ModelP {
	    public init(engine: any Engine, yBuilder: Instantiator<Y>) {
	        self.engine = engine
	        self.yBuilder = yBuilder
	    }

	    @Instantiated let engine: any Engine
	    @Instantiated let yBuilder: Instantiator<Y>
	}

	@Instantiable
	public final class Y: Instantiable {
	    public init(model: ModelP) {
	        self.model = model
	    }

	    @Instantiated let model: ModelP
	}

	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
	    public init(model: any ModelP, hloop: Hloop) {
	        self.model = model
	        self.hloop = hloop
	    }

	    @Instantiated let model: any ModelP
	    @Instantiated let hloop: Hloop
	}

	// module: Shop package: shop
	import App

	@Instantiable(fulfillingAdditionalTypes: [Engine.self])
	public final class LiveEngine: Instantiable, Engine {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable {
	    public init(library: Root) {
	        self.library = library
	    }

	    @Instantiated public let library: Root
	}
	"""#,
	"fill-builds-library-in-two-forms": #"""
	// module: Feature package: shop
	public protocol P0: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S0: Instantiable, @unchecked Sendable {
	    public init(p0: any P0) { self.p0 = p0 }
	    @Instantiated public let p0: any P0
	}

	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [P0.self])
	public final class F0: Instantiable, P0, @unchecked Sendable {
	    public init(s0OtherBuilder: SendableInstantiator<S0>, s0Builder: Instantiator<S0>) { self.s0OtherBuilder = s0OtherBuilder; self.s0Builder = s0Builder }
	    @Instantiated public let s0OtherBuilder: SendableInstantiator<S0>
	    @Instantiated public let s0Builder: Instantiator<S0>
	}

	@Instantiable(isRoot: true)
	public final class Home: Instantiable, @unchecked Sendable {
	    public init(s0Builder: S0) { self.s0Builder = s0Builder }
	    @Instantiated public let s0Builder: S0
	}
	"""#,
	"loop-reads-value-library-type-declares-lazily": #"""
	// module: App package: shop

	public final class Engine { public init() {} }

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {
	    }
	}

	@Instantiable
	public final class T: Instantiable {
	    public init(mark: Mark, next: Instantiator<M>, engine: Engine) {
	        self.mark = mark
	        self.next = next
	        self.engine = engine
	    }
	    @Received public let mark: Mark
	    @Instantiated public let next: Instantiator<M>
	    @Instantiated public let engine: Engine
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, tBuilder: Instantiator<T>) {
	        self.mark = mark
	        self.tBuilder = tBuilder
	    }
	    @Instantiated public let mark: Mark
	    @Instantiated public let tBuilder: Instantiator<T>
	}

	@Instantiable
	public final class M: Instantiable {
	    public init(cBuilder: Instantiator<C>, engine: Engine) {
	        self.cBuilder = cBuilder
	        self.engine = engine
	    }
	    @Instantiated public let cBuilder: Instantiator<C>
	    @Instantiated public let engine: Engine
	}

	@Instantiable(generateDependencyTree: true)
	public final class Two: Instantiable {
	    public init(tBuilder: Instantiator<T>, cBuilder: Instantiator<C>, mark: LazilyInstantiated<Mark>) {
	        self.tBuilder = tBuilder
	        self.cBuilder = cBuilder
	        self.mark = mark
	    }
	    @Instantiated public let tBuilder: Instantiator<T>
	    @Instantiated public let cBuilder: Instantiator<C>
	    @Instantiated public let mark: LazilyInstantiated<Mark>
	}

	// module: Shop package: shop
	import App

	@Instantiable
	extension Engine: Instantiable {
	    public static func instantiate() -> Engine {
	        Engine()
	    }
	}

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable, @unchecked Sendable {
	    public init(library: Two) {
	        self.library = library
	    }

	    @Instantiated public let library: Two
	}
	"""#,
	"three-builders-into-one-loop": #"""
	// module: App package: shop

	public final class Engine { public init() {} }

	@Instantiable
	public final class A: Instantiable {
	    public init(b: Instantiator<B>, engine: Engine) {
	        self.b = b
	        self.engine = engine
	    }

	    @Instantiated let b: Instantiator<B>
	    @Instantiated let engine: Engine
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(two: Instantiator<Two>) {
	        self.two = two
	    }

	    @Instantiated let two: Instantiator<Two>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Two: Instantiable {
	    public init(two: Instantiator<Two>, b: Instantiator<B>, a: Instantiator<A>) {
	        self.two = two
	        self.b = b
	        self.a = a
	    }

	    @Instantiated let two: Instantiator<Two>
	    @Instantiated let b: Instantiator<B>
	    @Instantiated let a: Instantiator<A>
	}

	// module: Shop package: shop
	import App

	@Instantiable
	extension Engine: Instantiable {
	    public static func instantiate() -> Engine {
	        Engine()
	    }
	}

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable, @unchecked Sendable {
	    public init(library: Two) {
	        self.library = library
	    }

	    @Instantiated public let library: Two
	}
	"""#,
	"lazy-row-builds-panel-and-screen-again": #"""
	// module: Feature package: featurepackage

	@Instantiable
	public final class Badge: Instantiable, Sendable {
	    public init() {
	    }

	}

	// module: App package: apppackage
	import Feature

	@Instantiable
	public final class Screen: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>?, badge: Badge?, childBuilder: SendableInstantiator<Child>) {
	        self.panelBuilder = panelBuilder
	        self.badge = badge
	        self.childBuilder = childBuilder
	    }

	    @Received(onlyIfAvailable: true) public let panelBuilder: SendableInstantiator<Panel>?
	    @Received(onlyIfAvailable: true) public let badge: Badge?
	    @Instantiated public let childBuilder: SendableInstantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable, Sendable {
	    public init(screenBuilder: SendableInstantiator<Screen>, badge: Badge) {
	        self.screenBuilder = screenBuilder
	        self.badge = badge
	    }

	    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
	    @Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Panel: Instantiable, Sendable {
	    public init(screenBuilder: SendableInstantiator<Screen>?, lazyRow: SendableLazilyInstantiated<Row>, badge: Badge?) {
	        self.screenBuilder = screenBuilder
	        self.lazyRow = lazyRow
	        self.badge = badge
	    }

	    @Received(onlyIfAvailable: true) public let screenBuilder: SendableInstantiator<Screen>?
	    @Instantiated public let lazyRow: SendableLazilyInstantiated<Row>
	    @Received(onlyIfAvailable: true) public let badge: Badge?
	}

	@Instantiable
	public final class Row: Instantiable, Sendable {
	    public init(badge: Badge, screenBuilder: SendableInstantiator<Screen>, panelBuilder: SendableInstantiator<Panel>) {
	        self.badge = badge
	        self.screenBuilder = screenBuilder
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let badge: Badge
	    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
	    @Instantiated public let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Host: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, badge: Badge, screenBuilder: SendableInstantiator<Screen>) {
	        self.panelBuilder = panelBuilder
	        self.badge = badge
	        self.screenBuilder = screenBuilder
	    }

	    @Instantiated public let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated public let badge: Badge
	    @Instantiated public let screenBuilder: SendableInstantiator<Screen>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(host: Host) {
	        self.host = host
	    }

	    @Instantiated public let host: Host
	}
	"""#,
	/// `Library`, a library type of the app, reads `leaf` only for `Parser`, which fills a place inside a loop of the types beneath it:
	/// the loop builds `Parser` again inside a `@Sendable` function, so `Library` has to take `leaf` in the `Sendable` form.
	"fill-in-sendable-loop-reads-library-value": #"""
	// module: Feature package: Feature
	public protocol Parsing {}
	public protocol Screening {}

	@Instantiable(generateDependencyTree: true)
	public final class Carrier: Instantiable {
	    public init(screenBuilder: ErasedInstantiator<(), any Screening>) {
	        self.screenBuilder = screenBuilder
	    }

	    @Instantiated(fulfilledByType: "Screen") public let screenBuilder: ErasedInstantiator<(), any Screening>
	}

	@Instantiable
	public final class Presenter: Instantiable {
	    public init(parserBuilder: SendableErasedInstantiator<(), any Parsing>) {
	        self.parserBuilder = parserBuilder
	    }

	    @Instantiated(fulfilledByType: "Parser") public let parserBuilder: SendableErasedInstantiator<(), any Parsing>
	}
	// module: App package: App
	import Feature

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Library: Instantiable {
	    public init(carrierBuilder: Instantiator<Carrier>) {
	        self.carrierBuilder = carrierBuilder
	    }

	    @Instantiated public let carrierBuilder: Instantiator<Carrier>
	}

	@Instantiable(fulfillingAdditionalTypes: [Parsing.self])
	public final class Parser: Instantiable, Parsing {
	    public init(presenterBuilder: Instantiator<Presenter>, leaf: Leaf) {
	        self.presenterBuilder = presenterBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let presenterBuilder: Instantiator<Presenter>
	    @Received public let leaf: Leaf
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(leaf: Leaf, library: Library) {
	        self.leaf = leaf
	        self.library = library
	    }

	    @Instantiated public let leaf: Leaf
	    @Instantiated public let library: Library
	}

	@Instantiable(fulfillingAdditionalTypes: [Screening.self])
	public final class Screen: Instantiable, Screening {
	    public init(parser: Parser) {
	        self.parser = parser
	    }

	    @Instantiated public let parser: Parser
	}
	"""#,
	"fill-in-sendable-loop-reads-value-only-if-available": #"""
	// module: Base package: shop
	public protocol CP: Sendable {}
	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(c: LazilyInstantiated<any CP>) {
	        self.c = c
	    }
	    @Instantiated public let c: LazilyInstantiated<any CP>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(aBuilder: SendableErasedInstantiator<(), any AP>, x: (any XP)?, r: (any XP)?) {
	        self.aBuilder = aBuilder
	        self.x = x
	        self.r = r
	    }
	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let x: (any XP)?
	    @Received(onlyIfAvailable: true) public let r: (any XP)?
	}
	// module: Upper package: shop
	import Base
	import Middle
	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(b: B) {
	        self.b = b
	    }
	    @Instantiated public let b: B
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A, r: (any XP)?) {
	        self.a = a
	        self.r = r
	    }
	    @Instantiated public let a: A
	    @Instantiated(onlyIfAvailable: true) public let r: (any XP)?
	}
	"""#,
	"loop-value-declared-under-second-name": #"""
	// module: App package: shop
	@Instantiable
	public final class Left: Instantiable {
	    public init(tok: Value) {
	        self.tok = tok
	    }

	    @Instantiated let tok: Value
	}

	@Instantiable
	public final class Mid: Instantiable {
	    public init(auth: LazilyInstantiated<Value>, reader: Reader) {
	        self.auth = auth
	        self.reader = reader
	    }

	    @Instantiated let auth: LazilyInstantiated<Value>
	    @Instantiated let reader: Reader
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(tok: Value?) {
	        self.tok = tok
	    }

	    @Received(onlyIfAvailable: true) let tok: Value?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Seam: Instantiable {
	    public init(auth: Value, left: Left) {
	        self.auth = auth
	        self.left = left
	    }

	    @Instantiated let auth: Value
	    @Instantiated let left: Left
	}

	@Instantiable
	public final class Value: Instantiable {
	    public init(midBuilder: Instantiator<Mid>) {
	        self.midBuilder = midBuilder
	    }

	    @Instantiated let midBuilder: Instantiator<Mid>
	}

	// module: Shop package: shop
	import App

	@Instantiable(isRoot: true)
	public final class Shop: Instantiable {
	    public init(library: Seam) {
	        self.library = library
	    }

	    @Instantiated public let library: Seam
	}
	"""#,
	"loop-builds-type-the-library-also-takes": #"""
	// module: Feature package: app

	@Instantiable
	public final class Ledger: Instantiable, @unchecked Sendable {
	    public init(accountBuilder: Instantiator<Account>) { self.accountBuilder = accountBuilder }
	    @Instantiated public let accountBuilder: Instantiator<Account>
	}

	@Instantiable
	public final class Account: Instantiable, @unchecked Sendable {
	    public init(accountBuilder: SendableInstantiator<Account>, ledger: Ledger) { self.accountBuilder = accountBuilder; self.ledger = ledger }
	    @Instantiated public let accountBuilder: SendableInstantiator<Account>
	    @Instantiated public let ledger: Ledger
	}

	@Instantiable
	public final class Reviewer: Instantiable, @unchecked Sendable {
	    public init(ledger: Ledger) { self.ledger = ledger }
	    @Received public let ledger: Ledger
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable, @unchecked Sendable {
	    public init(accountBuilder: Instantiator<Account>, reviewerBuilder: Instantiator<Reviewer>) { self.accountBuilder = accountBuilder; self.reviewerBuilder = reviewerBuilder }
	    @Instantiated public let accountBuilder: Instantiator<Account>
	    @Instantiated public let reviewerBuilder: Instantiator<Reviewer>
	}

	// module: App package: app
	import Feature

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(ledger: Ledger, screen: Screen) { self.ledger = ledger; self.screen = screen }
	    @Instantiated public let ledger: Ledger
	    @Instantiated public let screen: Screen
	}
	"""#,
	"loop-entered-at-two-types": #"""
	// module: Feature package: app

	public protocol Engine {}

	@Instantiable
	public final class Album: Instantiable {
	    public init(page: Page, motor: Motor) {
	        self.page = page
	        self.motor = motor
	    }

	    @Instantiated public let page: Page
	    @Instantiated public let motor: Motor
	}

	@Instantiable
	public final class Page: Instantiable {
	    public init(albumBuilder: Instantiator<Album>) {
	        self.albumBuilder = albumBuilder
	    }

	    @Instantiated public let albumBuilder: Instantiator<Album>
	}

	@Instantiable
	public final class Motor: Instantiable {
	    public init(engine: any Engine) {
	        self.engine = engine
	    }

	    @Instantiated public let engine: any Engine
	}

	@Instantiable
	public final class Shelf: Instantiable {
	    public init(albumBuilder: Instantiator<Album>, pageBuilder: Instantiator<Page>) {
	        self.albumBuilder = albumBuilder
	        self.pageBuilder = pageBuilder
	    }

	    @Instantiated public let albumBuilder: Instantiator<Album>
	    @Instantiated public let pageBuilder: Instantiator<Page>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Library: Instantiable {
	    public init(shelf: LazilyInstantiated<Shelf>) {
	        self.shelf = shelf
	    }

	    @Instantiated public let shelf: LazilyInstantiated<Shelf>
	}

	// module: App package: app
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Engine).self])
	public final class LiveEngine: Instantiable, Engine {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(library: Library) {
	        self.library = library
	    }

	    @Instantiated public let library: Library
	}
	"""#,
	"loop-entered-at-two-types-with-values-before-the-builder": #"""
	// module: Feature package: app

	public protocol Engine {}

	@Instantiable
	public final class Side: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Cover: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Album: Instantiable {
	    public init(side: Side, page: Page, motor: Motor) {
	        self.side = side
	        self.page = page
	        self.motor = motor
	    }

	    @Instantiated public let side: Side
	    @Instantiated public let page: Page
	    @Instantiated public let motor: Motor
	}

	@Instantiable
	public final class Page: Instantiable {
	    public init(cover: Cover, albumBuilder: Instantiator<Album>) {
	        self.cover = cover
	        self.albumBuilder = albumBuilder
	    }

	    @Instantiated public let cover: Cover
	    @Instantiated public let albumBuilder: Instantiator<Album>
	}

	@Instantiable
	public final class Motor: Instantiable {
	    public init(engine: any Engine) {
	        self.engine = engine
	    }

	    @Instantiated public let engine: any Engine
	}

	@Instantiable
	public final class Shelf: Instantiable {
	    public init(albumBuilder: Instantiator<Album>, pageBuilder: Instantiator<Page>) {
	        self.albumBuilder = albumBuilder
	        self.pageBuilder = pageBuilder
	    }

	    @Instantiated public let albumBuilder: Instantiator<Album>
	    @Instantiated public let pageBuilder: Instantiator<Page>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Library: Instantiable {
	    public init(shelf: LazilyInstantiated<Shelf>) {
	        self.shelf = shelf
	    }

	    @Instantiated public let shelf: LazilyInstantiated<Shelf>
	}

	// module: App package: app
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Engine).self])
	public final class LiveEngine: Instantiable, Engine {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(library: Library) {
	        self.library = library
	    }

	    @Instantiated public let library: Library
	}
	"""#,
	"loop-entered-behind-a-sendable-builder-two-types-away": #"""
	// module: Feature package: app

	public protocol Engine: Sendable {}

	@Instantiable
	public final class Album: Instantiable, @unchecked Sendable {
	    public init(page: Page, cover: Cover) {
	        self.page = page
	        self.cover = cover
	    }

	    @Instantiated public let page: Page
	    @Instantiated public let cover: Cover
	}

	@Instantiable
	public final class Cover: Instantiable, @unchecked Sendable {
	    public init(page: Page) {
	        self.page = page
	    }

	    @Instantiated public let page: Page
	}

	@Instantiable
	public final class Page: Instantiable, @unchecked Sendable {
	    public init(motor: Motor, photoBuilder: Instantiator<Photo>) {
	        self.motor = motor
	        self.photoBuilder = photoBuilder
	    }

	    @Instantiated public let motor: Motor
	    @Instantiated public let photoBuilder: Instantiator<Photo>
	}

	@Instantiable
	public final class Photo: Instantiable, @unchecked Sendable {
	    public init(albumBuilder: SendableInstantiator<Album>) {
	        self.albumBuilder = albumBuilder
	    }

	    @Instantiated public let albumBuilder: SendableInstantiator<Album>
	}

	@Instantiable
	public final class Motor: Instantiable, @unchecked Sendable {
	    public init(engine: any Engine) {
	        self.engine = engine
	    }

	    @Instantiated public let engine: any Engine
	}

	@Instantiable
	public final class Shelf: Instantiable, @unchecked Sendable {
	    public init(pageBuilder: Instantiator<Page>, coverBuilder: Instantiator<Cover>) {
	        self.pageBuilder = pageBuilder
	        self.coverBuilder = coverBuilder
	    }

	    @Instantiated public let pageBuilder: Instantiator<Page>
	    @Instantiated public let coverBuilder: Instantiator<Cover>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Library: Instantiable, @unchecked Sendable {
	    public init(shelfBuilder: Instantiator<Shelf>) {
	        self.shelfBuilder = shelfBuilder
	    }

	    @Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	// module: App package: app
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Engine).self])
	public final class LiveEngine: Instantiable, Engine {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(library: Library) {
	        self.library = library
	    }

	    @Instantiated public let library: Library
	}
	"""#,
	"loop-entered-at-one-type-behind-a-sendable-builder": #"""
	// module: Feature package: app

	public protocol Engine: Sendable {}

	@Instantiable
	public final class Album: Instantiable, @unchecked Sendable {
	    public init(photo: Photo, page: Page) {
	        self.photo = photo
	        self.page = page
	    }

	    @Instantiated public let photo: Photo
	    @Instantiated public let page: Page
	}

	@Instantiable
	public final class Page: Instantiable, @unchecked Sendable {
	    public init(photo: Photo) {
	        self.photo = photo
	    }

	    @Instantiated public let photo: Photo
	}

	@Instantiable
	public final class Photo: Instantiable, @unchecked Sendable {
	    public init(albumBuilder: SendableInstantiator<Album>, motor: Motor, pageBuilder: Instantiator<Page>) {
	        self.albumBuilder = albumBuilder
	        self.motor = motor
	        self.pageBuilder = pageBuilder
	    }

	    @Instantiated public let albumBuilder: SendableInstantiator<Album>
	    @Instantiated public let motor: Motor
	    @Instantiated public let pageBuilder: Instantiator<Page>
	}

	@Instantiable
	public final class Motor: Instantiable, @unchecked Sendable {
	    public init(engine: any Engine) {
	        self.engine = engine
	    }

	    @Instantiated public let engine: any Engine
	}

	@Instantiable
	public final class Shelf: Instantiable, @unchecked Sendable {
	    public init(albumBuilder: SendableInstantiator<Album>) {
	        self.albumBuilder = albumBuilder
	    }

	    @Instantiated public let albumBuilder: SendableInstantiator<Album>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Library: Instantiable, @unchecked Sendable {
	    public init(shelfBuilder: Instantiator<Shelf>) {
	        self.shelfBuilder = shelfBuilder
	    }

	    @Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	// module: App package: app
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Engine).self])
	public final class LiveEngine: Instantiable, Engine {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(library: Library) {
	        self.library = library
	    }

	    @Instantiated public let library: Library
	}
	"""#,
	"library-loops-through-fills-behind-a-sendable-builder": #"""
	// module: Library package: shop

	public protocol Ink: AnyObject, Sendable {}

	public protocol Printing: AnyObject, Sendable {}

	public protocol Scanning: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Office: Instantiable, @unchecked Sendable {
	    public init(printer: SendableLazilyInstantiated<any Printing>, scanner: SendableLazilyInstantiated<any Scanning>) {
	        self.printer = printer
	        self.scanner = scanner
	    }

	    @Instantiated public let printer: SendableLazilyInstantiated<any Printing>
	    @Instantiated public let scanner: SendableLazilyInstantiated<any Scanning>
	}

	// module: App package: shop
	import Library

	public final class AnyScanner: Sendable {
	    public init(_ value: Scanner) { self.value = value }
	    public let value: Scanner
	}

	public final class AnyPrinter: Sendable {
	    public init(_ value: Printer) { self.value = value }
	    public let value: Printer
	}

	@Instantiable(fulfillingAdditionalTypes: [Printing.self])
	public final class Printer: Instantiable, Printing, @unchecked Sendable {
	    public init(ink: (any Ink)?, scannerBuilder: SendableErasedInstantiator<(), AnyScanner>) {
	        self.ink = ink
	        self.scannerBuilder = scannerBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) public let ink: (any Ink)?
	    @Instantiated(fulfilledByType: "Scanner", erasedToConcreteExistential: true) public let scannerBuilder: SendableErasedInstantiator<(), AnyScanner>
	}

	@Instantiable(fulfillingAdditionalTypes: [Scanning.self])
	public final class Scanner: Instantiable, Scanning, @unchecked Sendable {
	    public init(printerBuilder: ErasedInstantiator<(), AnyPrinter>) {
	        self.printerBuilder = printerBuilder
	    }

	    @Instantiated(fulfilledByType: "Printer", erasedToConcreteExistential: true) public let printerBuilder: ErasedInstantiator<(), AnyPrinter>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(office: Office) {
	        self.office = office
	    }

	    @Instantiated public let office: Office
	}

	// module: Outer package: shop
	import App

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(desk: Desk) {
	        self.desk = desk
	    }

	    @Instantiated public let desk: Desk
	}
	"""#,
	"library-renames-value-under-its-own-label": #"""
	// module: Feature package: app

	public protocol Service: AnyObject {}

	public final class AnyService: Service {
	    public init(_ inner: any Service) {
	        self.inner = inner
	    }

	    public let inner: any Service
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
	public final class LiveService: Instantiable, Service {
	    public init() {}
	}

	@Instantiable
	public final class Leaf: Instantiable {
	    public init(service: AnyService?) {
	        self.service = service
	    }

	    @Received(onlyIfAvailable: true) public let service: AnyService?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Home: Instantiable {
	    public init(leafBuilder: Instantiator<Leaf>, service: AnyService?) {
	        self.leafBuilder = leafBuilder
	        self.service = service
	    }

	    @Instantiated public let leafBuilder: Instantiator<Leaf>
	    @Received(fulfilledByDependencyNamed: "service", ofType: AnyService.self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let service: AnyService?
	}

	// module: App package: app
	import Feature

	@Instantiable
	public final class Page: Instantiable {
	    public init(home: Home, service: AnyService) {
	        self.home = home
	        self.service = service
	    }

	    @Instantiated public let home: Home
	    @Instantiated(fulfilledByType: "LiveService", erasedToConcreteExistential: true) public let service: AnyService
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(pageBuilder: Instantiator<Page>, home: Home) {
	        self.pageBuilder = pageBuilder
	        self.home = home
	    }

	    @Instantiated public let pageBuilder: Instantiator<Page>
	    @Instantiated public let home: Home
	}
	"""#,
	"library-builds-itself-again-behind-sendable-builder-beneath-its-fill": #"""
	// module: Feature package: app

	public protocol Painting: Sendable {}
	public protocol Detecting: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Studio: Instantiable, @unchecked Sendable {
	    public init(deskBuilder: SendableInstantiator<Desk>, painting: LazilyInstantiated<any Painting>) {
	        self.deskBuilder = deskBuilder
	        self.painting = painting
	    }

	    @Instantiated public let deskBuilder: SendableInstantiator<Desk>
	    @Instantiated public let painting: LazilyInstantiated<any Painting>
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(studioBuilder: Instantiator<Studio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated public let studioBuilder: Instantiator<Studio>
	}

	// module: Middle package: app
	import Feature

	@Instantiable(generateDependencyTree: true)
	public final class Mixer: Instantiable, @unchecked Sendable {
	    public init(studioBuilder: SendableInstantiator<Studio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated public let studioBuilder: SendableInstantiator<Studio>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Painting).self])
	public final class Painter: Instantiable, Painting, @unchecked Sendable {
	    public init(studioBuilder: Instantiator<Studio>, detecting: (any Detecting)?) {
	        self.studioBuilder = studioBuilder
	        self.detecting = detecting
	    }

	    @Instantiated public let studioBuilder: Instantiator<Studio>
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}

	// module: App package: app
	import Feature
	import Middle

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}
	"""#,
	"library-builds-itself-again-behind-sendable-builder-beneath-fill-with-two-places": #"""
	// module: Feature package: app

	public protocol Painting: Sendable {}
	public protocol Detecting: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Studio: Instantiable, @unchecked Sendable {
	    public init(deskBuilder: SendableInstantiator<Desk>, painting: LazilyInstantiated<any Painting>) {
	        self.deskBuilder = deskBuilder
	        self.painting = painting
	    }

	    @Instantiated public let deskBuilder: SendableInstantiator<Desk>
	    @Instantiated public let painting: LazilyInstantiated<any Painting>
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(studioBuilder: Instantiator<Studio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated public let studioBuilder: Instantiator<Studio>
	}

	// module: Middle package: app
	import Feature

	@Instantiable(generateDependencyTree: true)
	public final class Mixer: Instantiable, @unchecked Sendable {
	    public init(studioBuilder: SendableInstantiator<Studio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated public let studioBuilder: SendableInstantiator<Studio>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Painting).self])
	public final class Painter: Instantiable, Painting, @unchecked Sendable {
	    public init(studioBuilder: Instantiator<Studio>, detecting: (any Detecting)?, brush: Brush) {
	        self.studioBuilder = studioBuilder
	        self.detecting = detecting
	        self.brush = brush
	    }

	    @Instantiated public let studioBuilder: Instantiator<Studio>
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	    @Instantiated public let brush: Brush
	}

	@Instantiable
	public final class Brush: Instantiable, @unchecked Sendable {
	    public init(detecting: (any Detecting)?) {
	        self.detecting = detecting
	    }

	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}

	// module: App package: app
	import Feature
	import Middle

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}
	"""#,
	"fills-build-library-again-behind-sendable-builder": #"""
	// module: Lib package: app

	public protocol Editing: Sendable {}
	public protocol Painting: Sendable {}
	public protocol Detecting: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Studio: Instantiable, @unchecked Sendable {
	    public init(deskBuilder: Instantiator<Desk>, painting: LazilyInstantiated<any Painting>, editing: any Editing) {
	        self.deskBuilder = deskBuilder
	        self.painting = painting
	        self.editing = editing
	    }

	    @Instantiated public let editing: any Editing
	    @Instantiated public let painting: LazilyInstantiated<any Painting>
	    @Instantiated public let deskBuilder: Instantiator<Desk>
	}

	public final class AnyStudio: @unchecked Sendable {
	    public init(_ value: Studio) {
	        self.value = value
	    }

	    public let value: Studio
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(studioBuilder: SendableInstantiator<Studio>, detecting: (any Detecting)?) {
	        self.studioBuilder = studioBuilder
	        self.detecting = detecting
	    }

	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	    @Instantiated public let studioBuilder: SendableInstantiator<Studio>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public final class Mixer: Instantiable, @unchecked Sendable {
	    public init(desk: Desk) {
	        self.desk = desk
	    }

	    @Instantiated public let desk: Desk
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Painting).self])
	public final class Painter: Instantiable, Painting, @unchecked Sendable {
	    public init(studioBuilder: ErasedInstantiator<(), AnyStudio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated(fulfilledByType: "Studio", erasedToConcreteExistential: true) public let studioBuilder: ErasedInstantiator<(), AnyStudio>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Editing).self])
	public final class Editor: Instantiable, Editing, @unchecked Sendable {
	    public init(studioBuilder: Instantiator<Studio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated public let studioBuilder: Instantiator<Studio>
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting, @unchecked Sendable {
	    public init() {}
	}
	"""#,
	"fills-build-library-again-behind-sendable-builder-of-its-loop": #"""
	// module: Lib package: app

	public protocol Editing: Sendable {}
	public protocol Painting: Sendable {}
	public protocol Detecting: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Studio: Instantiable, @unchecked Sendable {
	    public init(deskBuilder: Instantiator<Desk>, painting: LazilyInstantiated<any Painting>, editing: any Editing) {
	        self.deskBuilder = deskBuilder
	        self.painting = painting
	        self.editing = editing
	    }

	    @Instantiated public let editing: any Editing
	    @Instantiated public let painting: LazilyInstantiated<any Painting>
	    @Instantiated public let deskBuilder: Instantiator<Desk>
	}

	public final class AnyStudio: @unchecked Sendable {
	    public init(_ value: Studio) {
	        self.value = value
	    }

	    public let value: Studio
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(studioBuilder: SendableInstantiator<Studio>, detecting: (any Detecting)?) {
	        self.studioBuilder = studioBuilder
	        self.detecting = detecting
	    }

	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	    @Instantiated public let studioBuilder: SendableInstantiator<Studio>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public final class Mixer: Instantiable, @unchecked Sendable {
	    public init(studio: Studio) {
	        self.studio = studio
	    }

	    @Instantiated public let studio: Studio
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Painting).self])
	public final class Painter: Instantiable, Painting, @unchecked Sendable {
	    public init(studioBuilder: ErasedInstantiator<(), AnyStudio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated(fulfilledByType: "Studio", erasedToConcreteExistential: true) public let studioBuilder: ErasedInstantiator<(), AnyStudio>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Editing).self])
	public final class Editor: Instantiable, Editing, @unchecked Sendable {
	    public init(studioBuilder: Instantiator<Studio>) {
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated public let studioBuilder: Instantiator<Studio>
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting, @unchecked Sendable {
	    public init() {}
	}
	"""#,
	"place-left-beside-filled-one": #"""
	// module: Lib package: app

	public protocol Detecting: Sendable {}
	public protocol Providing {}

	@Instantiable(generateDependencyTree: true)
	public struct Loader: Instantiable {
	    public init(providing: any Providing, detecting: (any Detecting)?) {
	        self.providing = providing
	        self.detecting = detecting
	    }

	    @Instantiated let providing: any Providing
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(loaderBuilder: Instantiator<Loader>) {
	        self.loaderBuilder = loaderBuilder
	    }

	    @Instantiated public let loaderBuilder: Instantiator<Loader>
	}

	@Instantiable
	public final class Courier: Instantiable {
	    public init(editor: Editor) {
	        self.editor = editor
	    }

	    @Instantiated public let editor: Editor
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Mixer: Instantiable {
	    public init(courier: Courier) {
	        self.courier = courier
	    }

	    @Instantiated public let courier: Courier
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Providing).self])
	public final class Monitor: Instantiable, Providing {
	    public init() {}
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting {
	    public init() {}
	}
	"""#,
	"place-left-beside-filled-one-in-loop": #"""
	// module: Lib package: app

	public protocol Detecting: Sendable {}
	public protocol Providing {}

	@Instantiable(generateDependencyTree: true)
	public struct Loader: Instantiable {
	    public init(providing: any Providing, detecting: (any Detecting)?) {
	        self.providing = providing
	        self.detecting = detecting
	    }

	    @Instantiated let providing: any Providing
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(loaderBuilder: Instantiator<Loader>) {
	        self.loaderBuilder = loaderBuilder
	    }

	    @Instantiated public let loaderBuilder: Instantiator<Loader>
	}

	@Instantiable
	public final class Courier: Instantiable {
	    public init(editor: Editor, cache: Cache) {
	        self.editor = editor
	        self.cache = cache
	    }

	    @Instantiated public let editor: Editor
	    @Instantiated public let cache: Cache
	}

	@Instantiable
	public final class Cache: Instantiable {
	    public init(courierBuilder: Instantiator<Courier>) {
	        self.courierBuilder = courierBuilder
	    }

	    @Instantiated public let courierBuilder: Instantiator<Courier>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Mixer: Instantiable {
	    public init(courier: Courier) {
	        self.courier = courier
	    }

	    @Instantiated public let courier: Courier
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Providing).self])
	public final class Monitor: Instantiable, Providing {
	    public init() {}
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting {
	    public init() {}
	}
	"""#,
	"place-left-beside-filled-one-in-loop-read-directly": #"""
	// module: Lib package: app

	public protocol Detecting: Sendable {}
	public protocol Providing {}

	@Instantiable(generateDependencyTree: true)
	public struct Loader: Instantiable {
	    public init(providing: any Providing, detecting: (any Detecting)?) {
	        self.providing = providing
	        self.detecting = detecting
	    }

	    @Instantiated let providing: any Providing
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}

	@Instantiable
	public final class Courier: Instantiable {
	    public init(loaderBuilder: Instantiator<Loader>, cache: Cache) {
	        self.loaderBuilder = loaderBuilder
	        self.cache = cache
	    }

	    @Instantiated public let loaderBuilder: Instantiator<Loader>
	    @Instantiated public let cache: Cache
	}

	@Instantiable
	public final class Cache: Instantiable {
	    public init(courierBuilder: Instantiator<Courier>) {
	        self.courierBuilder = courierBuilder
	    }

	    @Instantiated public let courierBuilder: Instantiator<Courier>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Mixer: Instantiable {
	    public init(courier: Courier) {
	        self.courier = courier
	    }

	    @Instantiated public let courier: Courier
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Providing).self])
	public final class Monitor: Instantiable, Providing {
	    public init() {}
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting {
	    public init() {}
	}
	"""#,
	"place-left-beside-filled-one-in-loop-of-value": #"""
	// module: Lib package: app

	public protocol Detecting: Sendable {}
	public protocol Providing {}

	@Instantiable(generateDependencyTree: true)
	public struct Loader: Instantiable {
	    public init(providing: any Providing, detecting: (any Detecting)?) {
	        self.providing = providing
	        self.detecting = detecting
	    }

	    @Instantiated let providing: any Providing
	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(loader: Loader) {
	        self.loader = loader
	    }

	    @Instantiated public let loader: Loader
	}

	@Instantiable
	public final class Courier: Instantiable {
	    public init(editor: Editor, cache: Cache) {
	        self.editor = editor
	        self.cache = cache
	    }

	    @Instantiated public let editor: Editor
	    @Instantiated public let cache: Cache
	}

	@Instantiable
	public final class Cache: Instantiable {
	    public init(courierBuilder: Instantiator<Courier>) {
	        self.courierBuilder = courierBuilder
	    }

	    @Instantiated public let courierBuilder: Instantiator<Courier>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Mixer: Instantiable {
	    public init(courier: Courier) {
	        self.courier = courier
	    }

	    @Instantiated public let courier: Courier
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Providing).self])
	public final class Monitor: Instantiable, Providing {
	    public init() {}
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting {
	    public init() {}
	}
	"""#,
	"required-place-left-beside-filled-one-in-loop": #"""
	// module: Lib package: app

	public protocol Detecting: Sendable {}
	public protocol Providing {}

	@Instantiable(generateDependencyTree: true)
	public struct Loader: Instantiable {
	    public init(providing: any Providing, detecting: any Detecting) {
	        self.providing = providing
	        self.detecting = detecting
	    }

	    @Instantiated let providing: any Providing
	    @Instantiated public let detecting: any Detecting
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(loaderBuilder: Instantiator<Loader>) {
	        self.loaderBuilder = loaderBuilder
	    }

	    @Instantiated public let loaderBuilder: Instantiator<Loader>
	}

	@Instantiable
	public final class Courier: Instantiable {
	    public init(editor: Editor, cache: Cache) {
	        self.editor = editor
	        self.cache = cache
	    }

	    @Instantiated public let editor: Editor
	    @Instantiated public let cache: Cache
	}

	@Instantiable
	public final class Cache: Instantiable {
	    public init(courierBuilder: Instantiator<Courier>) {
	        self.courierBuilder = courierBuilder
	    }

	    @Instantiated public let courierBuilder: Instantiator<Courier>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public struct Mixer: Instantiable {
	    public init(courier: Courier) {
	        self.courier = courier
	    }

	    @Instantiated public let courier: Courier
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Providing).self])
	public final class Monitor: Instantiable, Providing {
	    public init() {}
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting {
	    public init() {}
	}
	"""#,
	"loop-reads-plain-and-sendable-lazy-value-of-one-label": #"""
	// module: Feature package: Shop

	public final class AnyList: Sendable {
	    public init(_ value: List) { self.value = value }
	    public let value: List
	}

	public final class AnyMenu: Sendable {
	    public init(_ value: Menu) { self.value = value }
	    public let value: Menu
	}

	@Instantiable
	public final class Account: Instantiable, @unchecked Sendable {
	    public init(boxedListBuilder: ErasedInstantiator<(), AnyList>) { self.boxedListBuilder = boxedListBuilder }
	    @Instantiated(fulfilledByType: "List", erasedToConcreteExistential: true) public let boxedListBuilder: ErasedInstantiator<(), AnyList>
	}

	@Instantiable
	public final class List: Instantiable, @unchecked Sendable {
	    public init(boxedMenuBuilder: ErasedInstantiator<(), AnyMenu>, accountBuilder: Instantiator<Account>, reader: Reader) { self.boxedMenuBuilder = boxedMenuBuilder; self.accountBuilder = accountBuilder; self.reader = reader }
	    @Instantiated(fulfilledByType: "Menu", erasedToConcreteExistential: true) public let boxedMenuBuilder: ErasedInstantiator<(), AnyMenu>
	    @Instantiated public let accountBuilder: Instantiator<Account>
	    @Instantiated public let reader: Reader
	}

	@Instantiable
	public final class Menu: Instantiable, @unchecked Sendable {
	    public init(accountBuilder: Instantiator<Account>, account: LazilyInstantiated<Account>) { self.accountBuilder = accountBuilder; self.account = account }
	    @Instantiated public let accountBuilder: Instantiator<Account>
	    @Instantiated public let account: LazilyInstantiated<Account>
	}

	@Instantiable
	public final class Reader: Instantiable, @unchecked Sendable {
	    public init(account: Account?) { self.account = account }
	    @Received(onlyIfAvailable: true) public let account: Account?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable, @unchecked Sendable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated public let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(account: SendableLazilyInstantiated<Account>) { self.account = account }
	    @Instantiated public let account: SendableLazilyInstantiated<Account>
	}

	// module: App package: Shop
	import Feature

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(account: Account, screen: Screen) { self.account = account; self.screen = screen }
	    @Instantiated public let account: Account
	    @Instantiated public let screen: Screen
	}
	"""#,
	"fill-behind-sendable-builder-builds-its-library-again": #"""
	// module: Lib package: app

	public protocol Painting: Sendable {}
	public protocol Detecting: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Studio: Instantiable, @unchecked Sendable {
	    public init(deskBuilder: SendableInstantiator<Desk>) {
	        self.deskBuilder = deskBuilder
	    }

	    @Instantiated public let deskBuilder: SendableInstantiator<Desk>
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(paintingBuilder: ErasedInstantiator<(), any Painting>) {
	        self.paintingBuilder = paintingBuilder
	    }

	    @Instantiated(fulfilledByType: "Painter") public let paintingBuilder: ErasedInstantiator<(), any Painting>
	}

	// module: App package: app
	import Lib

	@Instantiable(generateDependencyTree: true)
	public final class Mixer: Instantiable, @unchecked Sendable {
	    public init(studio: LazilyInstantiated<Studio>) {
	        self.studio = studio
	    }

	    @Instantiated public let studio: LazilyInstantiated<Studio>
	}

	@Instantiable
	public final class Painter: Instantiable, Painting, @unchecked Sendable {
	    public init(detecting: (any Detecting)?, studioBuilder: SendableInstantiator<Studio>) {
	        self.detecting = detecting
	        self.studioBuilder = studioBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
	    @Instantiated public let studioBuilder: SendableInstantiator<Studio>
	}

	// module: Top package: app
	import Lib
	import App

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(mixer: Mixer) {
	        self.mixer = mixer
	    }

	    @Instantiated public let mixer: Mixer
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Detecting).self])
	public final class Detector: Instantiable, Detecting, @unchecked Sendable {
	    public init() {}
	}
	"""#,
	"library-receives-its-own-lazy-value": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(x: LazilyInstantiated<S>?, m: M, hole: SendableLazilyInstantiated<any V>, other: ErasedInstantiator<(), any P>, gone: (any Gone)?) {
	        self.x = x
	        self.m = m
	        self.hole = hole
	        self.other = other
	        self.gone = gone
	    }

	    @Received(onlyIfAvailable: true) public let x: LazilyInstantiated<S>?

	    @Instantiated public let m: M

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableLazilyInstantiated<any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: ErasedInstantiator<(), any P>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(x: LazilyInstantiated<S>, mBuilder: SendableInstantiator<M>) {
	        self.x = x
	        self.mBuilder = mBuilder
	    }

	    @Instantiated public let x: LazilyInstantiated<S>

	    @Instantiated public let mBuilder: SendableInstantiator<M>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: SendableInstantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: SendableInstantiator<S>
	}

	@Instantiable
	public final class Fill2: Instantiable, P, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"library-receives-its-own-lazy-value-beside-a-value": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	public protocol Gone: Sendable {}

	@Instantiable
	public final class Clock: Instantiable, Sendable {
	    public init() {
	    }
	}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(x: LazilyInstantiated<S>?, clock: Clock?, m: M, hole: SendableLazilyInstantiated<any V>, other: ErasedInstantiator<(), any P>, gone: (any Gone)?) {
	        self.x = x
	        self.clock = clock
	        self.m = m
	        self.hole = hole
	        self.other = other
	        self.gone = gone
	    }

	    @Received(onlyIfAvailable: true) public let x: LazilyInstantiated<S>?

	    @Received(onlyIfAvailable: true) public let clock: Clock?

	    @Instantiated public let m: M

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableLazilyInstantiated<any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: ErasedInstantiator<(), any P>

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init() {
	    }
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(clock: Clock, x: LazilyInstantiated<S>, mBuilder: SendableInstantiator<M>) {
	        self.clock = clock
	        self.x = x
	        self.mBuilder = mBuilder
	    }

	    @Instantiated public let clock: Clock

	    @Instantiated public let x: LazilyInstantiated<S>

	    @Instantiated public let mBuilder: SendableInstantiator<M>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: SendableInstantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: SendableInstantiator<S>
	}

	@Instantiable
	public final class Fill2: Instantiable, P, @unchecked Sendable {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: Outer package: shop
	import Loops
	import App

	@Instantiable(fulfillingAdditionalTypes: [Gone.self])
	public final class RealGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class TopApp: Instantiable, @unchecked Sendable {
	    public init(topTop: Top) {
	        self.topTop = topTop
	    }

	    @Instantiated public let topTop: Top
	}
	"""#,
	"loop-entered-at-both-types-with-a-lazy-value": #"""
	// module: Feature package: app

	public protocol Engine: Sendable {}
	@Instantiable
	public final class Motor: Instantiable, @unchecked Sendable {
	    public init(engine: any Engine) {
	        self.engine = engine
	    }

	    @Instantiated public let engine: any Engine
	}

	@Instantiable
	public final class Album: Instantiable, @unchecked Sendable {
	    public init(photo: LazilyInstantiated<Photo>) {
	        self.photo = photo
	    }

	    @Instantiated public let photo: LazilyInstantiated<Photo>
	}

	@Instantiable
	public final class Photo: Instantiable, @unchecked Sendable {
	    public init(albumBuilder: Instantiator<Album>, motor: Motor) {
	        self.albumBuilder = albumBuilder
	        self.motor = motor
	    }

	    @Instantiated public let albumBuilder: Instantiator<Album>
	    @Instantiated public let motor: Motor
	}

	@Instantiable
	public final class Shelf: Instantiable, @unchecked Sendable {
	    public init(albumBuilder: SendableInstantiator<Album>, photo: Photo) {
	        self.albumBuilder = albumBuilder
	        self.photo = photo
	    }

	    @Instantiated public let albumBuilder: SendableInstantiator<Album>
	    @Instantiated public let photo: Photo
	}

	@Instantiable(generateDependencyTree: true)
	public final class Library: Instantiable, @unchecked Sendable {
	    public init(shelfBuilder: Instantiator<Shelf>) {
	        self.shelfBuilder = shelfBuilder
	    }

	    @Instantiated public let shelfBuilder: Instantiator<Shelf>
	}

	// module: App package: app
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Engine).self])
	public final class LiveEngine: Instantiable, Engine {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(library: Library) {
	        self.library = library
	    }

	    @Instantiated public let library: Library
	}
	"""#,
	"loop-entered-through-a-fill-and-at-another-type": #"""
	// module: Kit package: shop

	public protocol Ink: Sendable {}

	public protocol Pressing: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Stand: Instantiable, @unchecked Sendable {
	    public init(press: any Pressing) {
	        self.press = press
	    }

	    @Instantiated public let press: any Pressing
	}

	// module: Print package: shop
	import Kit

	@Instantiable(fulfillingAdditionalTypes: [Pressing.self])
	public final class Press: Instantiable, Pressing, @unchecked Sendable {
	    public init(trayBuilder: Instantiator<Tray>) {
	        self.trayBuilder = trayBuilder
	    }

	    @Instantiated public let trayBuilder: Instantiator<Tray>
	}

	@Instantiable
	public final class Tray: Instantiable, @unchecked Sendable {
	    public init(cartridgeBuilder: Instantiator<Cartridge>) {
	        self.cartridgeBuilder = cartridgeBuilder
	    }

	    @Instantiated public let cartridgeBuilder: Instantiator<Cartridge>
	}

	@Instantiable
	public final class Cartridge: Instantiable, @unchecked Sendable {
	    public init(ink: any Ink, pressBuilder: SendableInstantiator<Press>) {
	        self.ink = ink
	        self.pressBuilder = pressBuilder
	    }

	    @Instantiated public let ink: any Ink
	    @Instantiated public let pressBuilder: SendableInstantiator<Press>
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(stand: Stand) {
	        self.stand = stand
	    }

	    @Instantiated public let stand: Stand
	}

	@Instantiable(generateDependencyTree: true)
	public final class Office: Instantiable, @unchecked Sendable {
	    public init(desk: LazilyInstantiated<Desk>, tray: LazilyInstantiated<Tray>) {
	        self.desk = desk
	        self.tray = tray
	    }

	    @Instantiated public let desk: LazilyInstantiated<Desk>
	    @Instantiated public let tray: LazilyInstantiated<Tray>
	}

	// module: App package: shop
	import Kit
	import Print

	@Instantiable(fulfillingAdditionalTypes: [(any Ink).self])
	public final class LiveInk: Instantiable, Ink {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(office: Office) {
	        self.office = office
	    }

	    @Instantiated public let office: Office
	}
	"""#,
	"loop-entered-by-the-fills-of-two-places": #"""
	// module: Kit package: shop

	public protocol Ink: Sendable {}

	public protocol Pressing: AnyObject, Sendable {}

	public protocol Carrying: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Stand: Instantiable, @unchecked Sendable {
	    public init(press: any Pressing, tray: any Carrying) {
	        self.press = press
	        self.tray = tray
	    }

	    @Instantiated public let press: any Pressing
	    @Instantiated public let tray: any Carrying
	}

	// module: Print package: shop
	import Kit

	@Instantiable(fulfillingAdditionalTypes: [Pressing.self])
	public final class Press: Instantiable, Pressing, @unchecked Sendable {
	    public init(trayBuilder: Instantiator<Tray>) {
	        self.trayBuilder = trayBuilder
	    }

	    @Instantiated public let trayBuilder: Instantiator<Tray>
	}

	@Instantiable(fulfillingAdditionalTypes: [Carrying.self])
	public final class Tray: Instantiable, Carrying, @unchecked Sendable {
	    public init(cartridgeBuilder: Instantiator<Cartridge>, ink: any Ink) {
	        self.cartridgeBuilder = cartridgeBuilder
	        self.ink = ink
	    }

	    @Instantiated public let cartridgeBuilder: Instantiator<Cartridge>
	    @Instantiated public let ink: any Ink
	}

	@Instantiable
	public final class Cartridge: Instantiable, @unchecked Sendable {
	    public init(pressBuilder: SendableInstantiator<Press>) {
	        self.pressBuilder = pressBuilder
	    }

	    @Instantiated public let pressBuilder: SendableInstantiator<Press>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Office: Instantiable, @unchecked Sendable {
	    public init(stand: Stand) {
	        self.stand = stand
	    }

	    @Instantiated public let stand: Stand
	}

	// module: App package: shop
	import Kit
	import Print

	@Instantiable(fulfillingAdditionalTypes: [(any Ink).self])
	public final class LiveInk: Instantiable, Ink {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(office: Office) {
	        self.office = office
	    }

	    @Instantiated public let office: Office
	}
	"""#,
	"loop-made-again-holds-place-of-library-it-fills": #"""
	// module: Winch package: shop

	public protocol Winching: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Slip: Instantiable, @unchecked Sendable {
	    public init(winching: any Winching) {
	        self.winching = winching
	    }

	    @Instantiated public let winching: any Winching
	}

	// module: Harbor package: shop
	import Winch

	public protocol Powering: AnyObject, Sendable {}

	public protocol Signaling: AnyObject, Sendable {}

	@Instantiable(fulfillingAdditionalTypes: [(any Signaling).self])
	public final class Beacon: Instantiable, Signaling, @unchecked Sendable {
	    public init(quayBuilder: Instantiator<Quay>) {
	        self.quayBuilder = quayBuilder
	    }

	    @Instantiated public let quayBuilder: Instantiator<Quay>
	}

	@Instantiable
	public final class Seal: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Quay: Instantiable, @unchecked Sendable {
	    public init(dock: Dock, craneBuilder: Instantiator<Crane>) {
	        self.dock = dock
	        self.craneBuilder = craneBuilder
	    }

	    @Instantiated public let dock: Dock
	    @Instantiated public let craneBuilder: Instantiator<Crane>
	}

	@Instantiable
	public final class Crane: Instantiable, @unchecked Sendable {
	    public init(beacon: Beacon, hookBuilder: Instantiator<Hook>, seal: Seal) {
	        self.beacon = beacon
	        self.hookBuilder = hookBuilder
	        self.seal = seal
	    }

	    @Instantiated public let beacon: Beacon
	    @Instantiated public let hookBuilder: Instantiator<Hook>
	    @Instantiated public let seal: Seal
	}

	@Instantiable
	public final class Hook: Instantiable, @unchecked Sendable {
	    public init(quayBuilder: SendableInstantiator<Quay>) {
	        self.quayBuilder = quayBuilder
	    }

	    @Instantiated public let quayBuilder: SendableInstantiator<Quay>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Winching).self])
	public final class LiveWinch: Instantiable, Winching, @unchecked Sendable {
	    public init(powering: any Powering) {
	        self.powering = powering
	    }

	    @Instantiated public let powering: any Powering
	}

	@Instantiable
	public final class Dock: Instantiable, @unchecked Sendable {
	    public init(slip: Slip) {
	        self.slip = slip
	    }

	    @Instantiated public let slip: Slip
	}

	@Instantiable
	public final class Pier: Instantiable, @unchecked Sendable {
	    public init(signaling: any Signaling, quay: LazilyInstantiated<Quay>) {
	        self.signaling = signaling
	        self.quay = quay
	    }

	    @Instantiated public let signaling: any Signaling
	    @Instantiated public let quay: LazilyInstantiated<Quay>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Port: Instantiable, @unchecked Sendable {
	    public init(pierBuilder: Instantiator<Pier>) {
	        self.pierBuilder = pierBuilder
	    }

	    @Instantiated public let pierBuilder: Instantiator<Pier>
	}

	// module: App package: shop
	import Harbor
	import Winch

	@Instantiable(fulfillingAdditionalTypes: [(any Powering).self])
	public final class LivePowering: Instantiable, Powering, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(port: Port) {
	        self.port = port
	    }

	    @Instantiated public let port: Port
	}
	"""#,
	"loop-member-opens-library-whose-fill-reads-loop-mate": #"""
	// module: Winch package: shop

	public protocol Winching: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Slip: Instantiable, @unchecked Sendable {
	    public init(winching: any Winching) {
	        self.winching = winching
	    }

	    @Instantiated public let winching: any Winching
	}

	// module: Harbor package: shop
	import Winch

	public protocol Powering: AnyObject, Sendable {}

	@Instantiable
	public final class Anchor: Instantiable, @unchecked Sendable {
	    public init(slipBuilder: Instantiator<Slip>) {
	        self.slipBuilder = slipBuilder
	    }

	    @Received public let slipBuilder: Instantiator<Slip>
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Winching).self])
	public final class LiveWinch: Instantiable, Winching, @unchecked Sendable {
	    public init(anchorBuilder: Instantiator<Anchor>, powering: any Powering) {
	        self.anchorBuilder = anchorBuilder
	        self.powering = powering
	    }

	    @Received public let anchorBuilder: Instantiator<Anchor>
	    @Instantiated public let powering: any Powering
	}

	@Instantiable(generateDependencyTree: true)
	public final class Port: Instantiable, @unchecked Sendable {
	    public init(anchorBuilder: Instantiator<Anchor>, slipBuilder: Instantiator<Slip>) {
	        self.anchorBuilder = anchorBuilder
	        self.slipBuilder = slipBuilder
	    }

	    @Instantiated public let anchorBuilder: Instantiator<Anchor>
	    @Instantiated public let slipBuilder: Instantiator<Slip>
	}

	// module: App package: shop
	import Harbor
	import Winch

	@Instantiable(fulfillingAdditionalTypes: [(any Powering).self])
	public final class LivePowering: Instantiable, Powering, @unchecked Sendable {
	    public init() {
	    }

	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(port: Port) {
	        self.port = port
	    }

	    @Instantiated public let port: Port
	}
	"""#,
	"loop-entered-lazily-and-through-builder-holds-sendable-builder": #"""
	// module: Harbor package: shop

	public protocol Powering: AnyObject, Sendable {}

	public protocol Signaling: AnyObject, Sendable {}

	@Instantiable(fulfillingAdditionalTypes: [(any Signaling).self])
	public final class Beacon: Instantiable, Signaling, @unchecked Sendable {
	    public init(quayBuilder: Instantiator<Quay>) {
	        self.quayBuilder = quayBuilder
	    }

	    @Instantiated public let quayBuilder: Instantiator<Quay>
	}

	@Instantiable
	public final class Seal: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Quay: Instantiable, @unchecked Sendable {
	    public init(dock: Dock, craneBuilder: Instantiator<Crane>) {
	        self.dock = dock
	        self.craneBuilder = craneBuilder
	    }

	    @Instantiated public let dock: Dock
	    @Instantiated public let craneBuilder: Instantiator<Crane>
	}

	@Instantiable
	public final class Crane: Instantiable, @unchecked Sendable {
	    public init(beacon: Beacon, hookBuilder: Instantiator<Hook>, seal: Seal) {
	        self.beacon = beacon
	        self.hookBuilder = hookBuilder
	        self.seal = seal
	    }

	    @Instantiated public let beacon: Beacon
	    @Instantiated public let hookBuilder: Instantiator<Hook>
	    @Instantiated public let seal: Seal
	}

	@Instantiable
	public final class Hook: Instantiable, @unchecked Sendable {
	    public init(quayBuilder: SendableInstantiator<Quay>) {
	        self.quayBuilder = quayBuilder
	    }

	    @Instantiated public let quayBuilder: SendableInstantiator<Quay>
	}

	@Instantiable
	public final class Dock: Instantiable, @unchecked Sendable {
	    public init(powering: any Powering) {
	        self.powering = powering
	    }

	    @Instantiated public let powering: any Powering
	}

	@Instantiable
	public final class Pier: Instantiable, @unchecked Sendable {
	    public init(signaling: any Signaling, quay: LazilyInstantiated<Quay>) {
	        self.signaling = signaling
	        self.quay = quay
	    }

	    @Instantiated public let signaling: any Signaling
	    @Instantiated public let quay: LazilyInstantiated<Quay>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Port: Instantiable, @unchecked Sendable {
	    public init(pierBuilder: Instantiator<Pier>) {
	        self.pierBuilder = pierBuilder
	    }

	    @Instantiated public let pierBuilder: Instantiator<Pier>
	}

	// module: App package: shop
	import Harbor

	@Instantiable(fulfillingAdditionalTypes: [(any Powering).self])
	public final class LivePowering: Instantiable, Powering, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(port: Port) {
	        self.port = port
	    }

	    @Instantiated public let port: Port
	}
	"""#,
	"actor-with-own-tree-receives-lazy-value-in-loop": #"""
	// module: Base package: shop
	public protocol Signal: Sendable {}

	public final class AnySignal: @unchecked Sendable {
	    public init(_ signal: any Signal) {
	        self.signal = signal
	    }

	    let signal: any Signal
	}

	@Instantiable(generateDependencyTree: true)
	public actor Beacon: Instantiable {
	    public init(heardSignal: AnySignal?) {
	        self.heardSignal = heardSignal
	    }

	    @Received(fulfilledByDependencyNamed: "signal", ofType: (any Signal).self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let heardSignal: AnySignal?
	}
	// module: Middle package: shop
	import Base

	public protocol Pier: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Harbor: Instantiable, @unchecked Sendable {
	    public init(pier: any Pier) {
	        self.pier = pier
	    }

	    @Instantiated public let pier: any Pier
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Lamp: Sendable {}

	@Instantiable(fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier, @unchecked Sendable {
	    public init(lamp: any Lamp, beaconBuilder: SendableInstantiator<Beacon>, signal: any Signal) {
	        self.lamp = lamp
	        self.beaconBuilder = beaconBuilder
	        self.signal = signal
	    }

	    @Instantiated public let lamp: any Lamp
	    @Instantiated public let beaconBuilder: SendableInstantiator<Beacon>
	    @Instantiated public let signal: any Signal
	}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Signal).self])
	public final class Radio: Instantiable, Signal, @unchecked Sendable {
	    public init(beaconBuilder: SendableInstantiator<Beacon>, pierBuilder: Instantiator<LongPier>, farSignal: (any Signal)?) {
	        self.beaconBuilder = beaconBuilder
	        self.pierBuilder = pierBuilder
	        self.farSignal = farSignal
	    }

	    @Instantiated public let beaconBuilder: SendableInstantiator<Beacon>
	    @Instantiated public let pierBuilder: Instantiator<LongPier>
	    @Received(onlyIfAvailable: true) public let farSignal: (any Signal)?
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(harbor: Harbor, farSignal: any Signal) {
	        self.harbor = harbor
	        self.farSignal = farSignal
	    }

	    @Instantiated public let harbor: Harbor
	    @Instantiated public let farSignal: any Signal
	}
	"""#,
	"actors-with-own-tree-receive-lazy-value-from-one-function": #"""
	// module: Base package: shop
	public protocol Signal: Sendable {}

	public final class AnySignal: @unchecked Sendable {
	    public init(_ signal: any Signal) {
	        self.signal = signal
	    }

	    let signal: any Signal
	}

	@Instantiable(generateDependencyTree: true)
	public actor Beacon: Instantiable {
	    public init(heardSignal: AnySignal?) {
	        self.heardSignal = heardSignal
	    }

	    @Received(fulfilledByDependencyNamed: "signal", ofType: (any Signal).self, erasedToConcreteExistential: true, onlyIfAvailable: true) public let heardSignal: AnySignal?
	}
	// module: Upper package: shop
	import Base

	@Instantiable
	public final class Mast: Instantiable, @unchecked Sendable {
	    public init(beacon: Beacon, keeper: Keeper) {
	        self.beacon = beacon
	        self.keeper = keeper
	    }

	    @Instantiated public let beacon: Beacon
	    @Instantiated public let keeper: Keeper
	}

	@Instantiable
	public final class Keeper: Instantiable, @unchecked Sendable {
	    public init(beacon: Beacon) {
	        self.beacon = beacon
	    }

	    @Instantiated public let beacon: Beacon
	}

	@Instantiable
	public final class LongPier: Instantiable, @unchecked Sendable {
	    public init(mastBuilder: Instantiator<Mast>, signal: any Signal) {
	        self.mastBuilder = mastBuilder
	        self.signal = signal
	    }

	    @Instantiated public let mastBuilder: Instantiator<Mast>
	    @Instantiated public let signal: any Signal
	}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Signal).self])
	public final class Radio: Instantiable, Signal, @unchecked Sendable {
	    public init(mastBuilder: Instantiator<Mast>, pierBuilder: Instantiator<LongPier>, farSignal: (any Signal)?) {
	        self.mastBuilder = mastBuilder
	        self.pierBuilder = pierBuilder
	        self.farSignal = farSignal
	    }

	    @Instantiated public let mastBuilder: Instantiator<Mast>
	    @Instantiated public let pierBuilder: Instantiator<LongPier>
	    @Received(onlyIfAvailable: true) public let farSignal: (any Signal)?
	}

	// module: App package: shop
	import Base
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(farSignal: any Signal) {
	        self.farSignal = farSignal
	    }

	    @Instantiated public let farSignal: any Signal
	}
	"""#,
	"library-fills-builder-of-library-with-fill-that-leaves-place-open": #"""
	// module: Base package: shop
	public protocol Pier {}

	@Instantiable(generateDependencyTree: true)
	public final class Harbor: Instantiable {
	    public init(pierBuilder: ErasedInstantiator<(), any Pier>) {
	        self.pierBuilder = pierBuilder
	    }

	    @Instantiated(fulfilledByType: "LongPier") public let pierBuilder: ErasedInstantiator<(), any Pier>
	}
	// module: Middle package: shop
	import Base

	public protocol Lamp {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier {
	    public init(lamp: any Lamp, tide: Tide) {
	        self.lamp = lamp
	        self.tide = tide
	    }

	    @Instantiated public let lamp: any Lamp
	    @Instantiated public let tide: Tide
	}

	@Instantiable(generateDependencyTree: true)
	public final class Tide: Instantiable {
	    public init(backBuilder: Instantiator<Harbor>) {
	        self.backBuilder = backBuilder
	    }

	    @Instantiated public let backBuilder: Instantiator<Harbor>
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Buoy {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp {
	    public init(tide: Tide, buoy: (any Buoy)?) {
	        self.tide = tide
	        self.buoy = buoy
	    }

	    @Received public let tide: Tide
	    @Instantiated(onlyIfAvailable: true) public let buoy: (any Buoy)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Coast: Instantiable {
	    public init(harbor: Harbor) {
	        self.harbor = harbor
	    }

	    @Instantiated public let harbor: Harbor
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(coast: Coast, tide: Tide) {
	        self.coast = coast
	        self.tide = tide
	    }

	    @Instantiated public let coast: Coast
	    @Instantiated public let tide: Tide
	}
	"""#,
	"library-fills-builder-taking-value-with-fill-that-leaves-place-open": #"""
	// module: Base package: shop
	public protocol Pier {}

	@Instantiable(generateDependencyTree: true)
	public final class Harbor: Instantiable {
	    public init(pierBuilder: ErasedInstantiator<Tide, any Pier>) {
	        self.pierBuilder = pierBuilder
	    }

	    @Instantiated(fulfilledByType: "LongPier") public let pierBuilder: ErasedInstantiator<Tide, any Pier>
	}

	public final class Tide {
	    public init() {}
	}
	// module: Middle package: shop
	import Base

	public protocol Lamp {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier {
	    public init(tide: Tide, harborBuilder: Instantiator<Harbor>, lamp: any Lamp) {
	        self.tide = tide
	        self.harborBuilder = harborBuilder
	        self.lamp = lamp
	    }

	    @Forwarded public let tide: Tide
	    @Instantiated public let harborBuilder: Instantiator<Harbor>
	    @Instantiated public let lamp: any Lamp
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Buoy {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp {
	    public init(tide: Tide, buoy: (any Buoy)?) {
	        self.tide = tide
	        self.buoy = buoy
	    }

	    @Received public let tide: Tide
	    @Instantiated(onlyIfAvailable: true) public let buoy: (any Buoy)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Coast: Instantiable {
	    public init(harbor: Harbor) {
	        self.harbor = harbor
	    }

	    @Instantiated public let harbor: Harbor
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(coast: Coast) {
	        self.coast = coast
	    }

	    @Instantiated public let coast: Coast
	}
	"""#,
	"library-fills-two-places-with-fill-that-leaves-place-open": #"""
	// module: Base package: shop
	public protocol Pier {}

	public protocol Lamp {}

	@Instantiable(generateDependencyTree: true)
	public final class Harbor: Instantiable {
	    public init(pier: any Pier, lamp: any Lamp) {
	        self.pier = pier
	        self.lamp = lamp
	    }

	    @Instantiated public let pier: any Pier
	    @Instantiated public let lamp: any Lamp
	}

	@Instantiable(generateDependencyTree: true)
	public final class Tide: Instantiable {
	    public init() {}
	}
	// module: Middle package: shop
	import Base

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier {
	    public init(lamp: any Lamp) {
	        self.lamp = lamp
	    }

	    @Instantiated public let lamp: any Lamp
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Buoy {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp {
	    public init(tide: Tide, buoy: (any Buoy)?) {
	        self.tide = tide
	        self.buoy = buoy
	    }

	    @Instantiated public let tide: Tide
	    @Instantiated(onlyIfAvailable: true) public let buoy: (any Buoy)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Coast: Instantiable {
	    public init(harbor: Harbor) {
	        self.harbor = harbor
	    }

	    @Instantiated public let harbor: Harbor
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(coast: Coast) {
	        self.coast = coast
	    }

	    @Instantiated public let coast: Coast
	}
	"""#,
	"actor-that-leaves-place-open-in-fill-of-library": #"""
	// module: Base package: shop
	public protocol Pier: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Harbor: Instantiable, @unchecked Sendable {
	    public init(pierBuilder: SendableErasedInstantiator<Tide, any Pier>) {
	        self.pierBuilder = pierBuilder
	    }

	    @Instantiated(fulfilledByType: "LongPier") public let pierBuilder: SendableErasedInstantiator<Tide, any Pier>
	}

	public final class Tide: @unchecked Sendable {
	    public init() {}
	}
	// module: Middle package: shop
	import Base

	public protocol Lamp: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier, @unchecked Sendable {
	    public init(tide: Tide, harborBuilder: Instantiator<Harbor>, lamp: any Lamp) {
	        self.tide = tide
	        self.harborBuilder = harborBuilder
	        self.lamp = lamp
	    }

	    @Forwarded public let tide: Tide
	    @Instantiated public let harborBuilder: Instantiator<Harbor>
	    @Instantiated public let lamp: any Lamp
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Buoy: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public actor BrassLamp: Instantiable, Lamp {
	    public init(tide: Tide, buoy: (any Buoy)?) {
	        self.tide = tide
	        self.buoy = buoy
	    }

	    @Received public let tide: Tide
	    @Instantiated(onlyIfAvailable: true) public let buoy: (any Buoy)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Coast: Instantiable, @unchecked Sendable {
	    public init(harbor: Harbor) {
	        self.harbor = harbor
	    }

	    @Instantiated public let harbor: Harbor
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(coast: Coast) {
	        self.coast = coast
	    }

	    @Instantiated public let coast: Coast
	}
	"""#,
	"actor-whose-fill-leaves-place-open": #"""
	// module: Base package: shop
	public protocol Pier {}

	@Instantiable(generateDependencyTree: true)
	public actor Harbor: Instantiable {
	    public init(pierBuilder: ErasedInstantiator<(), any Pier>, tide: Tide) {
	        self.pierBuilder = pierBuilder
	        self.tide = tide
	    }

	    @Instantiated(fulfilledByType: "LongPier") public let pierBuilder: ErasedInstantiator<(), any Pier>
	    @Received public let tide: Tide
	}

	@Instantiable(generateDependencyTree: true, generatedInitializerAttributes: "nonisolated")
	@MainActor
	public final class Tide: Instantiable {
	    public nonisolated init() {}
	}
	// module: Middle package: shop
	import Base

	public protocol Lamp {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier {
	    public init(lamp: any Lamp, tide: LazilyInstantiated<Tide>) {
	        self.lamp = lamp
	        self.tide = tide
	    }

	    @Instantiated public let lamp: any Lamp
	    @Instantiated public let tide: LazilyInstantiated<Tide>
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Buoy {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp {
	    public init(tide: LazilyInstantiated<Tide>, buoy: (any Buoy)?) {
	        self.tide = tide
	        self.buoy = buoy
	    }

	    @Received public let tide: LazilyInstantiated<Tide>
	    @Instantiated(onlyIfAvailable: true) public let buoy: (any Buoy)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Coast: Instantiable {
	    public init(harbor: Harbor) {
	        self.harbor = harbor
	    }

	    @Instantiated public let harbor: Harbor
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(coast: Coast, tide: LazilyInstantiated<Tide>) {
	        self.coast = coast
	        self.tide = tide
	    }

	    @Instantiated public let coast: Coast
	    @Instantiated public let tide: LazilyInstantiated<Tide>
	}
	"""#,
	"library-built-again-behind-sendable-builder-above-fill-that-leaves-place-open": #"""
	// module: Base package: shop
	public protocol Pier: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Harbor: Instantiable, @unchecked Sendable {
	    public init(pier: any Pier, harborBuilder: SendableInstantiator<Harbor>) {
	        self.pier = pier
	        self.harborBuilder = harborBuilder
	    }

	    @Instantiated public let pier: any Pier
	    @Instantiated public let harborBuilder: SendableInstantiator<Harbor>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Tide: Instantiable, @unchecked Sendable {
	    public init(backBuilder: SendableInstantiator<Harbor>) {
	        self.backBuilder = backBuilder
	    }

	    @Instantiated public let backBuilder: SendableInstantiator<Harbor>
	}
	// module: Middle package: shop
	import Base

	public protocol Lamp: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Pier).self])
	public final class LongPier: Instantiable, Pier, @unchecked Sendable {
	    public init(lamp: any Lamp) {
	        self.lamp = lamp
	    }

	    @Instantiated public let lamp: any Lamp
	}
	// module: Upper package: shop
	import Base
	import Middle

	public protocol Buoy: Sendable {}

	public final class AnyTide: @unchecked Sendable {
	    public init(_ tide: Tide) {}
	}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp, @unchecked Sendable {
	    public init(tideBuilder: SendableErasedInstantiator<(), AnyTide>, buoy: (any Buoy)?) {
	        self.tideBuilder = tideBuilder
	        self.buoy = buoy
	    }

	    @Received public let tideBuilder: SendableErasedInstantiator<(), AnyTide>
	    @Instantiated(onlyIfAvailable: true) public let buoy: (any Buoy)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Coast: Instantiable, @unchecked Sendable {
	    public init(harbor: Harbor, tideBuilder: SendableErasedInstantiator<(), AnyTide>) {
	        self.harbor = harbor
	        self.tideBuilder = tideBuilder
	    }

	    @Instantiated public let harbor: Harbor
	    @Instantiated(fulfilledByType: "Tide", erasedToConcreteExistential: true) public let tideBuilder: SendableErasedInstantiator<(), AnyTide>
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(coast: Coast, tideBuilder: SendableErasedInstantiator<(), AnyTide>) {
	        self.coast = coast
	        self.tideBuilder = tideBuilder
	    }

	    @Instantiated public let coast: Coast
	    @Instantiated(fulfilledByType: "Tide", erasedToConcreteExistential: true) public let tideBuilder: SendableErasedInstantiator<(), AnyTide>
	}
	"""#,
	"actor-in-loop-with-fill-that-is-forwarded-value": #"""
	// module: Base package: shop
	public protocol Lamp: Sendable {}
	public protocol Buoy: Sendable {}

	@Instantiable
	public final class Tide: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public actor Harbor: Instantiable {
	    public init(lampBuilder: ErasedInstantiator<Tide, any Lamp>) {
	        self.lampBuilder = lampBuilder
	    }

	    @Instantiated(fulfilledByType: "BrassLamp") public let lampBuilder: ErasedInstantiator<Tide, any Lamp>
	}
	// module: Library package: shop
	import Base

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lamp).self])
	public final class BrassLamp: Instantiable, Lamp, @unchecked Sendable {
	    public init(tide: Tide, harborBuilder: Instantiator<Harbor>, buoyBuilder: SendableErasedInstantiator<(), any Buoy>) {
	        self.tide = tide
	        self.harborBuilder = harborBuilder
	        self.buoyBuilder = buoyBuilder
	    }

	    @Forwarded public let tide: Tide
	    @Instantiated public let harborBuilder: Instantiator<Harbor>
	    @Instantiated(fulfilledByType: "RedBuoy") public let buoyBuilder: SendableErasedInstantiator<(), any Buoy>
	}
	// module: App package: shop
	import Base
	import Library

	@Instantiable(fulfillingAdditionalTypes: [(any Buoy).self])
	public final class RedBuoy: Instantiable, Buoy, @unchecked Sendable {
	    public init(tide: Tide) {
	        self.tide = tide
	    }

	    @Received public let tide: Tide
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(harbor: Harbor) {
	        self.harbor = harbor
	    }

	    @Instantiated public let harbor: Harbor
	}
	"""#,
]
