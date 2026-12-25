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

/// The sources of `SafeDIToolLibraryLaterRoundTests`’ apps by name, written as `libraryOwnTreeAppSources` are.
let libraryLaterRoundSources: [String: String] = [
	"service-between": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>, c: any CP) {
	        self.bBuilder = bBuilder
	        self.c = c
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	    @Instantiated public let c: any CP
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(aBuilder: SendableErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(d: D) {
	        self.d = d
	    }

	    @Instantiated public let d: D
	}

	@Instantiable
	public final class D: Instantiable, @unchecked Sendable {
	    public init(b: B) {
	        self.b = b
	    }

	    @Instantiated public let b: B
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"lazy-place-and-service-between": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>, c: LazilyInstantiated<any CP>) {
	        self.bBuilder = bBuilder
	        self.c = c
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	    @Instantiated public let c: LazilyInstantiated<any CP>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(x: any XP, aBuilder: SendableErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.x = x
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated public let x: any XP
	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(d: D) {
	        self.d = d
	    }

	    @Instantiated public let d: D
	}

	@Instantiable
	public final class D: Instantiable, @unchecked Sendable {
	    public init(b: B) {
	        self.b = b
	    }

	    @Instantiated public let b: B
	}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any XP).self])
	public final class X: Instantiable, XP, @unchecked Sendable {
	    public init() {
	    }
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"library-built-directly": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(c: any CP, bBuilder: Instantiator<B>) {
	        self.c = c
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let c: any CP
	    @Instantiated public let bBuilder: Instantiator<B>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(x: any XP, aBuilder: SendableErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.x = x
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated public let x: any XP
	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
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

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any XP).self])
	public final class X: Instantiable, XP, @unchecked Sendable {
	    public init() {
	    }
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"library-behind-plain-builder": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>, c: any CP) {
	        self.bBuilder = bBuilder
	        self.c = c
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	    @Instantiated public let c: any CP
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(aBuilder: SendableErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(d: D) {
	        self.d = d
	    }

	    @Instantiated public let d: D
	}

	@Instantiable
	public final class D: Instantiable, @unchecked Sendable {
	    public init(b: Instantiator<B>) {
	        self.b = b
	    }

	    @Instantiated public let b: Instantiator<B>
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"sendable-builder-of-the-first-library": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(c: any CP, e: LazilyInstantiated<any EP>) {
	        self.c = c
	        self.e = e
	    }

	    @Instantiated public let c: any CP
	    @Instantiated public let e: LazilyInstantiated<any EP>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(aBuilder: ErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated(fulfilledByType: "A") public let aBuilder: ErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable(fulfillingAdditionalTypes: [(any EP).self])
	public final class E: Instantiable, EP, @unchecked Sendable {
	    public init(gone: any Gone) {
	        self.gone = gone
	    }

	    @Instantiated public let gone: any Gone
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(gone: (any Gone)?, b: SendableInstantiator<B>) {
	        self.gone = gone
	        self.b = b
	    }

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	    @Instantiated public let b: SendableInstantiator<B>
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"optional-place-declared-first": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(c: any CP, bBuilder: Instantiator<B>) {
	        self.c = c
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let c: any CP
	    @Instantiated public let bBuilder: Instantiator<B>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(gone: (any Gone)?, aBuilder: SendableErasedInstantiator<(), any AP>) {
	        self.gone = gone
	        self.aBuilder = aBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(d: D) {
	        self.d = d
	    }

	    @Instantiated public let d: D
	}

	@Instantiable
	public final class D: Instantiable, @unchecked Sendable {
	    public init(b: B) {
	        self.b = b
	    }

	    @Instantiated public let b: B
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"lazy-library-and-second-optional-place": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(c: any CP, bBuilder: Instantiator<B>) {
	        self.c = c
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let c: any CP
	    @Instantiated public let bBuilder: Instantiator<B>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(aBuilder: SendableErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(b: LazilyInstantiated<B>, gone: (any Gone)?) {
	        self.b = b
	        self.gone = gone
	    }

	    @Instantiated public let b: LazilyInstantiated<B>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"lazy-place": #"""
	// module: Base package: shop

	public protocol CP: Sendable {}
	public protocol EP: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(c: LazilyInstantiated<any CP>, bBuilder: Instantiator<B>) {
	        self.c = c
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let c: LazilyInstantiated<any CP>
	    @Instantiated public let bBuilder: Instantiator<B>
	}
	// module: Middle package: shop
	import Base
	public protocol AP: Sendable {}
	public protocol XP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any CP).self])
	public final class C: Instantiable, CP, @unchecked Sendable {
	    public init(gone: (any Gone)?, aBuilder: SendableErasedInstantiator<(), any AP>) {
	        self.gone = gone
	        self.aBuilder = aBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	    @Instantiated(fulfilledByType: "A") public let aBuilder: SendableErasedInstantiator<(), any AP>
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

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"two-ways-back": #"""
	// module: Loop package: shop
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class A: Instantiable, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>) {
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(a: A, cBuilder: Instantiator<C>) {
	        self.a = a
	        self.cBuilder = cBuilder
	    }

	    @Instantiated public let a: A
	    @Instantiated public let cBuilder: Instantiator<C>
	}

	@Instantiable(generateDependencyTree: true)
	public final class C: Instantiable, @unchecked Sendable {
	    public init(a: A, aBuilder: Instantiator<A>, gone: (any Gone)?) {
	        self.a = a
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated public let a: A
	    @Instantiated public let aBuilder: Instantiator<A>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: App package: shop
	import Loop

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"two-ways-back-and-forwarded-user": #"""
	// module: Loop package: shop
	public protocol Gone: Sendable {}

	public struct User: Sendable {
	    public init(number: Int) {
	        self.number = number
	    }

	    public let number: Int
	}

	@Instantiable(generateDependencyTree: true)
	public final class A: Instantiable, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>) {
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(user: User, a: A, cBuilder: Instantiator<C>) {
	        self.user = user
	        self.a = a
	        self.cBuilder = cBuilder
	    }

	    @Forwarded public let user: User
	    @Instantiated public let a: A
	    @Instantiated public let cBuilder: Instantiator<C>
	}

	@Instantiable(generateDependencyTree: true)
	public final class C: Instantiable, @unchecked Sendable {
	    public init(a: A, aBuilder: Instantiator<A>, gone: (any Gone)?) {
	        self.a = a
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated public let a: A
	    @Instantiated public let aBuilder: Instantiator<A>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: App package: shop
	import Loop

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init(user: User) {
	        self.user = user
	    }

	    @Received public let user: User
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"two-ways-back-through-three-modules": #"""
	// module: Base package: shop
	public protocol AP: Sendable {}
	public protocol Gone: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class C: Instantiable, @unchecked Sendable {
	    public init(a: any AP, aBuilder: ErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.a = a
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Instantiated public let a: any AP
	    @Instantiated(fulfilledByType: "A") public let aBuilder: ErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: Middle package: shop
	import Base

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(a: any AP, cBuilder: Instantiator<C>) {
	        self.a = a
	        self.cBuilder = cBuilder
	    }

	    @Instantiated public let a: any AP
	    @Instantiated public let cBuilder: Instantiator<C>
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>) {
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init() {
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
	"two-ways-back-through-three-modules-and-forwarded-user": #"""
	// module: Base package: shop
	public protocol AP: Sendable {}
	public protocol Gone: Sendable {}

	public struct User: Sendable {
	    public init(number: Int) {
	        self.number = number
	    }

	    public let number: Int
	}

	@Instantiable(generateDependencyTree: true)
	public final class C: Instantiable, @unchecked Sendable {
	    public init(user: User, a: any AP, aBuilder: ErasedInstantiator<(), any AP>, gone: (any Gone)?) {
	        self.user = user
	        self.a = a
	        self.aBuilder = aBuilder
	        self.gone = gone
	    }

	    @Received public let user: User
	    @Instantiated public let a: any AP
	    @Instantiated(fulfilledByType: "A") public let aBuilder: ErasedInstantiator<(), any AP>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}
	// module: Middle package: shop
	import Base

	@Instantiable(generateDependencyTree: true)
	public final class B: Instantiable, @unchecked Sendable {
	    public init(user: User, a: any AP, cBuilder: Instantiator<C>) {
	        self.user = user
	        self.a = a
	        self.cBuilder = cBuilder
	    }

	    @Forwarded public let user: User
	    @Instantiated public let a: any AP
	    @Instantiated public let cBuilder: Instantiator<C>
	}
	// module: Upper package: shop
	import Base
	import Middle

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any AP).self])
	public final class A: Instantiable, AP, @unchecked Sendable {
	    public init(bBuilder: Instantiator<B>) {
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let bBuilder: Instantiator<B>
	}
	// module: App package: shop
	import Base
	import Middle
	import Upper

	@Instantiable(fulfillingAdditionalTypes: [(any Gone).self])
	public final class LiveGone: Instantiable, Gone, @unchecked Sendable {
	    public init(user: User) {
	        self.user = user
	    }

	    @Received public let user: User
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a: A) {
	        self.a = a
	    }

	    @Instantiated public let a: A
	}
	"""#,
]
