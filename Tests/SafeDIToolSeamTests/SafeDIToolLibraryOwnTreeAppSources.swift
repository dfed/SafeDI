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

/// The sources of `SafeDIToolLibraryOwnTreeAgainstOneModuleTests`' apps by name, each module after a
/// `// module: Name package: Package` line, in the order the modules depend on one another, with every type's properties
/// in the order written.
let libraryOwnTreeAppSources: [String: String] = [
	"filled-1-739": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(x: (any V)?, hole: SendableErasedInstantiator<(), any V>, other: ErasedInstantiator<(), any P>) {
	        self.x = x
	        self.hole = hole
	        self.other = other
	    }

	    @Received(onlyIfAvailable: true) public let x: (any V)?

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableErasedInstantiator<(), any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: ErasedInstantiator<(), any P>
	}

	public final class AnyS: @unchecked Sendable {
	    public init(_ value: S) { self.value = value }
	    public let value: S
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(x: any V, sBuilder: SendableInstantiator<S>, fillBuilder: SendableInstantiator<Fill>) {
	        self.x = x
	        self.sBuilder = sBuilder
	        self.fillBuilder = fillBuilder
	    }

	    @Instantiated(fulfilledByType: "Fill") public let x: any V

	    @Instantiated public let sBuilder: SendableInstantiator<S>

	    @Instantiated public let fillBuilder: SendableInstantiator<Fill>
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
	    public init(fill2Builder: Instantiator<Fill2>) {
	        self.fill2Builder = fill2Builder
	    }

	    @Instantiated public let fill2Builder: Instantiator<Fill2>
	}

	// module: Main package: shop
	import Loops
	import App

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(top: Top) {
	        self.top = top
	    }

	    @Instantiated public let top: Top
	}
	"""#,
	"filled-1-686": #"""
	// module: Loops package: shop

	public protocol P: Sendable {}

	public protocol V: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(x: (any V)?, mBuilder: SendableInstantiator<M>, hole: SendableLazilyInstantiated<any V>, other: ErasedInstantiator<(), any P>, count: Int) {
	        self.x = x
	        self.mBuilder = mBuilder
	        self.hole = hole
	        self.other = other
	        self.count = count
	    }

	    @Received(onlyIfAvailable: true) public let x: (any V)?

	    @Instantiated public let mBuilder: SendableInstantiator<M>

	    @Instantiated(fulfilledByType: "Fill") public let hole: SendableLazilyInstantiated<any V>

	    @Instantiated(fulfilledByType: "Fill2") public let other: ErasedInstantiator<(), any P>

	    @Forwarded public let count: Int
	}

	public final class AnyS: @unchecked Sendable {
	    public init(_ value: S) { self.value = value }
	    public let value: S
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init(x: (any V)?) {
	        self.x = x
	    }

	    @Received(onlyIfAvailable: true) public let x: (any V)?
	}

	// module: App package: shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(x: any V, m: M, mBuilder: Instantiator<M>) {
	        self.x = x
	        self.m = m
	        self.mBuilder = mBuilder
	    }

	    @Instantiated(fulfilledByType: "Fill") public let x: any V

	    @Instantiated public let m: M

	    @Instantiated public let mBuilder: Instantiator<M>
	}

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(sBuilder: ErasedInstantiator<Int, AnyS>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated(fulfilledByType: "S", erasedToConcreteExistential: true) public let sBuilder: ErasedInstantiator<Int, AnyS>
	}

	@Instantiable
	public final class Fill2: Instantiable, P, @unchecked Sendable {
	    public init(fill2Builder: Instantiator<Fill2>) {
	        self.fill2Builder = fill2Builder
	    }

	    @Instantiated public let fill2Builder: Instantiator<Fill2>
	}

	// module: Main package: shop
	import Loops
	import App

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(top: Top) {
	        self.top = top
	    }

	    @Instantiated public let top: Top
	}
	"""#,
	"levels-in-hand-plain-builder-beside-loop": #"""
	// module: Lib package: shop

	public protocol Place {}

	@Instantiable
	public final class Queue: Instantiable {
	    public init(place: (any Place)?, serviceBuilder: SendableInstantiator<Service>) {
	        self.place = place
	        self.serviceBuilder = serviceBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) let place: (any Place)?
	    @Instantiated let serviceBuilder: SendableInstantiator<Service>
	}

	@Instantiable
	public final class Service: Instantiable {
	    public init(queueBuilder: Instantiator<Queue>, serviceBuilder1: Instantiator<Service>) {
	        self.queueBuilder = queueBuilder
	        self.serviceBuilder1 = serviceBuilder1
	    }

	    @Instantiated let queueBuilder: Instantiator<Queue>
	    @Instantiated let serviceBuilder1: Instantiator<Service>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(queueBuilderTop: Instantiator<Queue>) {
	        self.queueBuilderTop = queueBuilderTop
	    }

	    @Instantiated let queueBuilderTop: Instantiator<Queue>
	}

	// module: App package: shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Place.self])
	public final class Fill: Instantiable, Place {
	    public init() {
	    }

	}
	"""#,
	"levels-in-hand-sendable-builder-beside-plain-loop": #"""
	// module: Lib package: shop

	public protocol Place {}

	@Instantiable
	public final class Queue: Instantiable {
	    public init(place: (any Place)?, serviceBuilder: Instantiator<Service>) {
	        self.place = place
	        self.serviceBuilder = serviceBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) let place: (any Place)?
	    @Instantiated let serviceBuilder: Instantiator<Service>
	}

	@Instantiable
	public final class Service: Instantiable {
	    public init(queueBuilder: Instantiator<Queue>, otherBuilder: SendableInstantiator<Other>) {
	        self.queueBuilder = queueBuilder
	        self.otherBuilder = otherBuilder
	    }

	    @Instantiated let queueBuilder: Instantiator<Queue>
	    @Instantiated let otherBuilder: SendableInstantiator<Other>
	}

	@Instantiable
	public final class Plain: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Safe: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Other: Instantiable {
	    public init(place: (any Place)?) { self.place = place }
	    @Instantiated(onlyIfAvailable: true) let place: (any Place)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(queueBuilderTop: Instantiator<Queue>) {
	        self.queueBuilderTop = queueBuilderTop
	    }

	    @Instantiated let queueBuilderTop: Instantiator<Queue>
	}

	// module: App package: shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screen: Screen) {
	        self.screen = screen
	    }

	    @Instantiated let screen: Screen
	}

	@Instantiable(fulfillingAdditionalTypes: [Place.self])
	public final class Fill: Instantiable, Place {
	    public init() {
	    }

	}
	"""#,
	"inner-place-t1-n0-required-none-plain": #"""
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
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n1-ifAvailable-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n1-ifAvailable-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n1-ifAvailable-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n1-ifAvailable-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n1-required-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n1-required-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n1-required-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n1-required-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n2-ifAvailable-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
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
	    public init(user: User, outer: Outer0) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n2-ifAvailable-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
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
	    public init(user: User, outer: Outer0) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n2-ifAvailable-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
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
	    public init(outer: Outer0) { self.outer = outer }

	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n2-ifAvailable-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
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
	    public init(outer: Outer0) { self.outer = outer }

	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t1-n2-required-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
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
	    public init(user: User, outer: Outer0) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n2-required-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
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
	    public init(user: User, outer: Outer0) { self.user = user; self.outer = outer }
	    @Forwarded public let user: User
	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n2-required-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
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
	    public init(outer: Outer0) { self.outer = outer }

	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t1-n2-required-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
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
	    public init(outer: Outer0) { self.outer = outer }

	    @Instantiated public let outer: Outer0
	}

	@Instantiable
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n0-required-none-plain": #"""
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
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n1-ifAvailable-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n1-ifAvailable-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n1-ifAvailable-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n1-ifAvailable-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n1-required-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n1-required-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n1-required-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n1-required-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n2-ifAvailable-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n2-ifAvailable-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n2-ifAvailable-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n2-ifAvailable-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t2-n2-required-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n2-required-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n2-required-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t2-n2-required-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n0-required-none-plain": #"""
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
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n1-ifAvailable-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n1-ifAvailable-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n1-ifAvailable-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n1-ifAvailable-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n1-required-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n1-required-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n1-required-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n1-required-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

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
	public struct D0: Instantiable, P0 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n2-ifAvailable-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n2-ifAvailable-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n2-ifAvailable-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n2-ifAvailable-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User?) { self.user = user }
	    @Received(onlyIfAvailable: true) public let user: User?
	}
	"""#,
	"inner-place-t3-n2-required-forwarded-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n2-required-forwarded-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n2-required-none-builder": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: ErasedInstantiator<(), any P0>) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: ErasedInstantiator<(), any P0>
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: ErasedInstantiator<(), any P1>) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: ErasedInstantiator<(), any P1>
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"inner-place-t3-n2-required-none-plain": #"""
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

	public protocol P0 {}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(next: any P0) { self.next = next }
	    @Instantiated(fulfilledByType: "D0") public let next: any P0
	}

	@Instantiable(generateDependencyTree: true)
	public struct Outer0: Instantiable {
	    public init(opened: Instantiator<Screen>) { self.opened = opened }
	    @Instantiated public let opened: Instantiator<Screen>
	}

	// module: Mid1 package: shop
	import Lib
	import Mid0

	public protocol P1 {}

	@Instantiable
	public final class D0: Instantiable, P0 {
	    public init(next: any P1) { self.next = next }
	    @Instantiated(fulfilledByType: "D1") public let next: any P1
	}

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
	public struct D1: Instantiable, P1 {
	    public init(user: User) { self.user = user }
	    @Received public let user: User
	}
	"""#,
	"nearer-builder-erased_panelpass_othertype_decl_mid": #"""
	// module: Feature package: shop

	public protocol Detail: AnyObject, Sendable {}
	public protocol Widget: AnyObject, Sendable {}

	@Instantiable
	public final class Session: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Cache: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Label: Instantiable, @unchecked Sendable {
	    public init(session: Session) { self.session = session }
	    @Received public let session: Session
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable, @unchecked Sendable {
	    public init(label: Label, detailBuilder: ErasedInstantiator<(), any Detail>) { self.label = label; self.detailBuilder = detailBuilder }
	    @Instantiated public let label: Label
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detailBuilder: ErasedInstantiator<(), any Detail>
	}

	@Instantiable
	public final class FeatureDetail: Detail, Instantiable, @unchecked Sendable {
	    public init() {}
	}

	public final class AnyDetailFactory { public let b: ErasedInstantiator<(), any Detail>; public init(_ b: ErasedInstantiator<(), any Detail>) { self.b = b } }

	@Instantiable(generateDependencyTree: true)
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(detailBuilder: ErasedInstantiator<(), any Detail>, widget: any Widget) { self.detailBuilder = detailBuilder; self.widget = widget }
	    @Received public let detailBuilder: ErasedInstantiator<(), any Detail>
	    @Instantiated public let widget: any Widget
	}

	// module: Middle package: shop
	import Feature

	@Instantiable(generateDependencyTree: true)
	public final class Outer: Instantiable, @unchecked Sendable {
	    public init(session: Session, screen: Screen) { self.session = session; self.screen = screen }
	    @Instantiated public let session: Session
	    @Instantiated public let screen: Screen
	}

	// module: App package: shop
	import Feature
	import Middle

	@Instantiable
	public final class Other: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class PlainDetail: Detail, Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(fulfillingAdditionalTypes: [Widget.self])
	public final class DefaultWidget: Widget, Instantiable, @unchecked Sendable {
	    public init(detailBuilder: Instantiator<Other>?) { self.detailBuilder = detailBuilder }
	    @Received(onlyIfAvailable: true) public let detailBuilder: Instantiator<Other>?
	}

	@Instantiable
	public final class DefaultDetail: Detail, Instantiable, @unchecked Sendable {
	    public init(cache: SendableLazilyInstantiated<Cache>, panel: Panel) { self.cache = cache; self.panel = panel }
	    @Received public let cache: SendableLazilyInstantiated<Cache>
	    @Instantiated public let panel: Panel
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(cache: SendableLazilyInstantiated<Cache>, outer: Outer) { self.cache = cache; self.outer = outer }
	    @Instantiated public let cache: SendableLazilyInstantiated<Cache>
	    @Instantiated public let outer: Outer
	}
	"""#,
	"inner-library-value-declared": #"""
	// module: Lib package: shop
	public struct User: Sendable { public init(name: String) { self.name = name }
	    public let name: String }
	public protocol Detail {}

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Screen: Instantiable {
	    public init(user: User, session: Session, section: Section) { self.user = user; self.session = session; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let session: Session
	    @Instantiated public let section: Section
	}

	@Instantiable(generateDependencyTree: true)
	public final class Section: Instantiable {
	    public init(detail: any Detail) { self.detail = detail }
	    @Instantiated(fulfilledByType: "DefaultDetail") public let detail: any Detail
	}

	// module: App package: shop
	import Lib

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, directBuilder: Instantiator<Direct>) { self.screenBuilder = screenBuilder; self.directBuilder = directBuilder }
	    @Instantiated public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let directBuilder: Instantiator<Direct>
	}

	@Instantiable
	public final class Direct: Instantiable {
	    public init(user: User, section: Section) { self.user = user; self.section = section }
	    @Forwarded public let user: User
	    @Instantiated public let section: Section
	}

	@Instantiable
	public final class DefaultDetail: Instantiable, Detail {
	    public init(user: User, session: Session?) { self.user = user; self.session = session }
	    @Received public let user: User
	    @Received(onlyIfAvailable: true) public let session: Session?
	}
	"""#,
	"library-builds-library-of-its-module": #"""
	// module: Lib package: shop
	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) { self.shared = shared }
	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) { self.hole = hole }
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib1: Instantiable {
	    public init(token: Token, inner: Lib2, b: B) { self.token = token; self.inner = inner; self.b = b }
	    @Instantiated public let token: Token
	    @Instantiated public let inner: Lib2
	    @Instantiated public let b: B
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib2: Instantiable {
	    public init(b: B) { self.b = b }
	    @Instantiated public let b: B
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?) { self.token = token }
	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib1: Lib1, lib2: Lib2) { self.lib1 = lib1; self.lib2 = lib2 }
	    @Instantiated public let lib1: Lib1
	    @Instantiated public let lib2: Lib2
	}
	"""#,
	"two-libraries-build-one-type": #"""
	// module: Lib package: shop
	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) { self.shared = shared }
	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) { self.hole = hole }
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) { self.token = token; self.shared = shared }
	    @Instantiated public let token: Token
	    @Instantiated public let shared: Shared
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib1: Instantiable {
	    public init(a: A) { self.a = a }
	    @Instantiated public let a: A
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib2: Instantiable {
	    public init(b: B) { self.b = b }
	    @Instantiated public let b: B
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?) { self.token = token }
	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib1: Lib1, lib2: Lib2) { self.lib1 = lib1; self.lib2 = lib2 }
	    @Instantiated public let lib1: Lib1
	    @Instantiated public let lib2: Lib2
	}
	"""#,
	"declared-not-handed": #"""
	// module: Lib package: shop
	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    @Received public let shared: Shared
	    public init(shared: Shared) { self.shared = shared }
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) { self.shared = shared }
	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) { self.hole = hole }
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(shared: Shared, token: Token) { self.shared = shared; self.token = token }
	    @Instantiated public let shared: Shared
	    @Instantiated public let token: Token
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(shared: Shared, token: Token, a: A, b: B) { self.shared = shared; self.token = token; self.a = a; self.b = b }
	    @Instantiated public let shared: Shared
	    @Instantiated public let token: Token
	    @Instantiated public let a: A
	    @Instantiated public let b: B
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?) { self.token = token }
	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) { self.lib = lib }
	    @Instantiated public let lib: Lib
	}
	"""#,
	"loop-eager": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V, aBuilder: A) {
	        self.hole = hole
	        self.aBuilder = aBuilder
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V

	    @Instantiated public let aBuilder: A
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"closes-eager": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?, aBuilder: A) {
	        self.token = token
	        self.aBuilder = aBuilder
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Instantiated public let aBuilder: A
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"again-eager": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?, libBuilder: Lib) {
	        self.token = token
	        self.libBuilder = libBuilder
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Instantiated public let libBuilder: Lib
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"plain": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"loop": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V, aBuilder: Instantiator<A>) {
	        self.hole = hole
	        self.aBuilder = aBuilder
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"closes": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?, aBuilder: Instantiator<A>) {
	        self.token = token
	        self.aBuilder = aBuilder
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"again": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token?, libBuilder: Instantiator<Lib>) {
	        self.token = token
	        self.libBuilder = libBuilder
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Instantiated public let libBuilder: Instantiator<Lib>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"sendable": #"""
	// module: Lib package: shop

	public protocol V: AnyObject, Sendable {}

	@Instantiable
	public final class Token: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(token: Token, sharedBuilder: SendableInstantiator<Shared>) {
	        self.token = token
	        self.sharedBuilder = sharedBuilder
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let sharedBuilder: SendableInstantiator<Shared>
	}

	@Instantiable
	public final class Shared: Instantiable, Sendable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(token: Token) {
	        self.token = token
	    }

	    @Received public let token: Token
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"loop-innerReader": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(token: Token, a: A, c: C) {
	        self.token = token
	        self.a = a
	        self.c = c
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let a: A

	    @Instantiated public let c: C
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(reader: Reader, api: any Api, bBuilder: Instantiator<B>) {
	        self.reader = reader
	        self.api = api
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let reader: Reader

	    @Instantiated public let api: any Api

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(tag: Tag?) {
	        self.tag = tag
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(token: Token?, mark: Mark?) {
	        self.token = token
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"loop-innerReader-twoEntries": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(token: Token, a: A, c: C, b: B) {
	        self.token = token
	        self.a = a
	        self.c = c
	        self.b = b
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let a: A

	    @Instantiated public let c: C

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(reader: Reader, api: any Api, bBuilder: Instantiator<B>) {
	        self.reader = reader
	        self.api = api
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let reader: Reader

	    @Instantiated public let api: any Api

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(tag: Tag?) {
	        self.tag = tag
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(token: Token?, mark: Mark?) {
	        self.token = token
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"loop-fillReadsTag": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(token: Token, a: A, c: C) {
	        self.token = token
	        self.a = a
	        self.c = c
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let a: A

	    @Instantiated public let c: C
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(reader: Reader, api: any Api, bBuilder: Instantiator<B>) {
	        self.reader = reader
	        self.api = api
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let reader: Reader

	    @Instantiated public let api: any Api

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(tag: Tag?) {
	        self.tag = tag
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(token: Token?, mark: Mark?, tag: Tag?) {
	        self.token = token
	        self.mark = mark
	        self.tag = tag
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Received(onlyIfAvailable: true) public let mark: Mark?

	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"loop-fillReadsTag-twoEntries": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(token: Token, a: A, c: C, b: B) {
	        self.token = token
	        self.a = a
	        self.c = c
	        self.b = b
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let a: A

	    @Instantiated public let c: C

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(reader: Reader, api: any Api, bBuilder: Instantiator<B>) {
	        self.reader = reader
	        self.api = api
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let reader: Reader

	    @Instantiated public let api: any Api

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(tag: Tag?) {
	        self.tag = tag
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(token: Token?, mark: Mark?, tag: Tag?) {
	        self.token = token
	        self.mark = mark
	        self.tag = tag
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?

	    @Received(onlyIfAvailable: true) public let mark: Mark?

	    @Received(onlyIfAvailable: true) public let tag: Tag?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"loop-noReader-plain": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(tag: Tag, a: A, c: C) {
	        self.tag = tag
	        self.a = a
	        self.c = c
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let a: A

	    @Instantiated public let c: C
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(api: any Api, bBuilder: Instantiator<B>) {
	        self.api = api
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let api: any Api

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(tag: Tag?, mark: Mark?) {
	        self.tag = tag
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"loop-noReader-markInLoop": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(tag: Tag, a: A, c: C) {
	        self.tag = tag
	        self.a = a
	        self.c = c
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let a: A

	    @Instantiated public let c: C
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(api: any Api, bBuilder: Instantiator<B>) {
	        self.api = api
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let api: any Api

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, mark: Mark, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(tag: Tag?, mark: Mark?) {
	        self.tag = tag
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"loop-noReader-deep": #"""
	// module: Lib package: shop
	public protocol Api: AnyObject {}
	@Instantiable
	public final class Tag: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hub: Instantiable {
	    public init(tag: Tag, a: A, c: C) {
	        self.tag = tag
	        self.a = a
	        self.c = c
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let a: A

	    @Instantiated public let c: C
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(mark: Mark, aBuilder: Instantiator<A>) {
	        self.mark = mark
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(part: Part, bBuilder: Instantiator<B>) {
	        self.part = part
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let part: Part

	    @Instantiated public let bBuilder: Instantiator<B>
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(tag: Tag, aBuilder: Instantiator<A>) {
	        self.tag = tag
	        self.aBuilder = aBuilder
	    }

	    @Instantiated public let tag: Tag

	    @Instantiated public let aBuilder: Instantiator<A>
	}

	@Instantiable
	public final class Part: Instantiable {
	    public init(api: any Api) {
	        self.api = api
	    }

	    @Instantiated public let api: any Api
	}

	// module: App package: shop
	import Lib
	@Instantiable(fulfillingAdditionalTypes: [Api.self])
	public final class LiveApi: Instantiable, Api {
	    public init(tag: Tag?, mark: Mark?) {
	        self.tag = tag
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let tag: Tag?

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""#,
	"sendable-nonSendableValue-required": #"""
	// module: Lib package: shop

	public protocol V: AnyObject, Sendable {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(token: Token, sharedBuilder: SendableInstantiator<Shared>) {
	        self.token = token
	        self.sharedBuilder = sharedBuilder
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let sharedBuilder: SendableInstantiator<Shared>
	}

	@Instantiable
	public final class Shared: Instantiable, Sendable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(token: Token) {
	        self.token = token
	    }

	    @Received public let token: Token
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"sendable-nonSendableValue-onlyIfAvailable": #"""
	// module: Lib package: shop

	public protocol V: AnyObject, Sendable {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(a: A, b: B) {
	        self.a = a
	        self.b = b
	    }

	    @Instantiated public let a: A

	    @Instantiated public let b: B
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(token: Token, shared: Shared) {
	        self.token = token
	        self.shared = shared
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let shared: Shared
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(token: Token, sharedBuilder: SendableInstantiator<Shared>) {
	        self.token = token
	        self.sharedBuilder = sharedBuilder
	    }

	    @Instantiated public let token: Token

	    @Instantiated public let sharedBuilder: SendableInstantiator<Shared>
	}

	@Instantiable
	public final class Shared: Instantiable, Sendable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	// module: App package: shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V, @unchecked Sendable {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"internal-type-beneath-fill": #"""
	// module: Lib package: shop

	public protocol V: AnyObject {}

	@Instantiable
	final class Hidden: Instantiable {
	    init() {}
	}

	@Instantiable
	public final class Box: Instantiable {
	    public init(hidden: Hidden) {
	        self.hidden = hidden
	    }

	    @Instantiated let hidden: Hidden
	}

	@Instantiable
	public final class Shared: Instantiable {
	    public init(hole: any V) {
	        self.hole = hole
	    }

	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable {
	    public init(shared: Shared) {
	        self.shared = shared
	    }

	    @Instantiated public let shared: Shared
	}

	// module: App package: other
	import Lib

	@Instantiable
	public final class Fill: Instantiable, V {
	    public init(box: Box) {
	        self.box = box
	    }

	    @Instantiated public let box: Box
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"loop-closed-under-other-name": #"""
	// module: Navigation package: Shop

	public protocol Routing: AnyObject {}

	@Instantiable(generateDependencyTree: true)
	public final class Entry: Instantiable {
	    public init(listBuilder: Instantiator<List>) {
	        self.listBuilder = listBuilder
	    }

	    @Instantiated public let listBuilder: Instantiator<List>
	}

	@Instantiable
	public final class List: Instantiable {
	    public init(editorBuilder: Instantiator<Editor>, detailBuilder: Instantiator<Detail>) {
	        self.editorBuilder = editorBuilder
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let editorBuilder: Instantiator<Editor>
	    @Instantiated public let detailBuilder: Instantiator<Detail>
	}

	@Instantiable
	public final class Editor: Instantiable {
	    public init(routing: any Routing, summaryBuilder: Instantiator<Summary>) {
	        self.routing = routing
	        self.summaryBuilder = summaryBuilder
	    }

	    @Instantiated public let routing: any Routing
	    @Instantiated public let summaryBuilder: Instantiator<Summary>
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(summaryBuilder: Instantiator<Summary>) {
	        self.summaryBuilder = summaryBuilder
	    }

	    @Instantiated public let summaryBuilder: Instantiator<Summary>
	}

	@Instantiable
	public final class Summary: Instantiable {
	    public init(homeBuilder: Instantiator<List>) {
	        self.homeBuilder = homeBuilder
	    }

	    @Instantiated public let homeBuilder: Instantiator<List>
	}

	// module: App package: Shop
	import Navigation

	@Instantiable(fulfillingAdditionalTypes: [Routing.self])
	public final class AppRouting: Instantiable, Routing {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(entry: Entry) {
	        self.entry = entry
	    }

	    @Instantiated public let entry: Entry
	}
	"""#,
	"loop-with-two-entrances": #"""
	// module: Navigation package: Shop

	public final class ListModel {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Entry: Instantiable {
	    public init(listBuilder: Instantiator<List>, searchBuilder: Instantiator<Search>) {
	        self.listBuilder = listBuilder
	        self.searchBuilder = searchBuilder
	    }

	    @Instantiated public let listBuilder: Instantiator<List>
	    @Instantiated public let searchBuilder: Instantiator<Search>
	}

	@Instantiable
	public final class List: Instantiable {
	    public init(model: ListModel, detailBuilder: Instantiator<Detail>) {
	        self.model = model
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let model: ListModel
	    @Instantiated public let detailBuilder: Instantiator<Detail>
	}

	@Instantiable
	public final class Search: Instantiable {
	    public init(detailBuilder: Instantiator<Detail>) {
	        self.detailBuilder = detailBuilder
	    }

	    @Instantiated public let detailBuilder: Instantiator<Detail>
	}

	@Instantiable
	public final class DetailModel: Instantiable {
	    public init() {
	    }
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(model: DetailModel, listBuilder: Instantiator<List>) {
	        self.model = model
	        self.listBuilder = listBuilder
	    }

	    @Instantiated public let model: DetailModel
	    @Instantiated public let listBuilder: Instantiator<List>
	}

	// module: App package: Shop
	import Navigation

	@Instantiable
	extension ListModel: Instantiable {
	    public static func instantiate() -> ListModel {
	        ListModel()
	    }
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(entry: Entry) {
	        self.entry = entry
	    }

	    @Instantiated public let entry: Entry
	}
	"""#,
	"loop-with-sendable-builder-entered-through-another-library": #"""
	// module: Kit package: Shop

	public protocol Ink: Sendable {}

	public protocol Picture: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Frame: Instantiable, @unchecked Sendable {
	    public init(picture: any Picture) {
	        self.picture = picture
	    }

	    @Instantiated public let picture: any Picture
	}

	// module: Print package: Shop
	import Kit

	@Instantiable(fulfillingAdditionalTypes: [(any Picture).self])
	public final class Gallery: Instantiable, Picture, @unchecked Sendable {
	    public init(albumBuilder: Instantiator<Album>) {
	        self.albumBuilder = albumBuilder
	    }

	    @Instantiated public let albumBuilder: Instantiator<Album>
	}

	@Instantiable
	public final class Album: Instantiable, @unchecked Sendable {
	    public init(shelfBuilder: Instantiator<Shelf>, ink: any Ink) {
	        self.shelfBuilder = shelfBuilder
	        self.ink = ink
	    }

	    @Instantiated public let shelfBuilder: Instantiator<Shelf>
	    @Instantiated public let ink: any Ink
	}

	@Instantiable
	public final class Shelf: Instantiable, @unchecked Sendable {
	    public init(galleryBuilder: SendableInstantiator<Gallery>) {
	        self.galleryBuilder = galleryBuilder
	    }

	    @Instantiated public let galleryBuilder: SendableInstantiator<Gallery>
	}

	@Instantiable
	public final class Desk: Instantiable, @unchecked Sendable {
	    public init(frame: Frame) {
	        self.frame = frame
	    }

	    @Instantiated public let frame: Frame
	}

	@Instantiable(generateDependencyTree: true)
	public final class Office: Instantiable, @unchecked Sendable {
	    public init(album: LazilyInstantiated<Album>, desk: LazilyInstantiated<Desk>) {
	        self.album = album
	        self.desk = desk
	    }

	    @Instantiated public let album: LazilyInstantiated<Album>
	    @Instantiated public let desk: LazilyInstantiated<Desk>
	}

	// module: App package: Shop
	import Kit
	import Print

	@Instantiable(fulfillingAdditionalTypes: [(any Ink).self])
	public final class LiveInk: Instantiable, Ink, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(office: Office) {
	        self.office = office
	    }

	    @Instantiated public let office: Office
	}
	"""#,
	"loop-of-sendable-library-builders-whose-fill-builds-one-again": #"""
	// module: Stages package: Shop

	public protocol Prop: AnyObject, Sendable {}

	public protocol Glow: Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class Stage: Instantiable, @unchecked Sendable {
	    public init(motorBuilder: SendableInstantiator<Motor>, prop: ErasedInstantiator<(), any Prop>) {
	        self.motorBuilder = motorBuilder
	        self.prop = prop
	    }

	    @Instantiated public let motorBuilder: SendableInstantiator<Motor>
	    @Instantiated(fulfilledByType: "Puppet") public let prop: ErasedInstantiator<(), any Prop>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Motor: Instantiable, @unchecked Sendable {
	    public init(stageBuilder: SendableInstantiator<Stage>) {
	        self.stageBuilder = stageBuilder
	    }

	    @Instantiated public let stageBuilder: SendableInstantiator<Stage>
	}

	// module: Theaters package: Shop
	import Stages

	@Instantiable
	public final class Puppet: Instantiable, Prop, @unchecked Sendable {
	    public init(stageBuilder: SendableInstantiator<Stage>, glow: (any Glow)?) {
	        self.stageBuilder = stageBuilder
	        self.glow = glow
	    }

	    @Instantiated public let stageBuilder: SendableInstantiator<Stage>
	    @Instantiated(onlyIfAvailable: true) public let glow: (any Glow)?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Theater: Instantiable, @unchecked Sendable {
	    public init(motor: LazilyInstantiated<Motor>) {
	        self.motor = motor
	    }

	    @Instantiated public let motor: LazilyInstantiated<Motor>
	}

	// module: App package: Shop
	import Stages
	import Theaters

	@Instantiable(fulfillingAdditionalTypes: [(any Glow).self])
	public final class LiveGlow: Instantiable, Glow, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(theater: Theater) {
	        self.theater = theater
	    }

	    @Instantiated public let theater: Theater
	}
	"""#,
	"loop-entered-plainly-with-sendable-way-around": #"""
	// module: Loops package: Shop

	public protocol V: AnyObject, Sendable {}

	public protocol P: AnyObject, Sendable {}

	public protocol Gone: AnyObject, Sendable {}

	@Instantiable(generateDependencyTree: true)
	public final class S: Instantiable, @unchecked Sendable {
	    public init(mBuilder: SendableInstantiator<M>, hole: any V, other: SendableErasedInstantiator<(), any P>, gone: (any Gone)?) {
	        self.mBuilder = mBuilder
	        self.hole = hole
	        self.other = other
	        self.gone = gone
	    }

	    @Instantiated public let mBuilder: SendableInstantiator<M>
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	    @Instantiated(fulfilledByType: "Fill2") public let other: SendableErasedInstantiator<(), any P>
	    @Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?
	}

	@Instantiable
	public final class M: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	// module: Mid package: Shop
	import Loops

	@Instantiable(generateDependencyTree: true)
	public final class Top: Instantiable, @unchecked Sendable {
	    public init(fillBuilder: Instantiator<Fill>) {
	        self.fillBuilder = fillBuilder
	    }

	    @Instantiated public let fillBuilder: Instantiator<Fill>
	}

	@Instantiable
	public final class Fill: Instantiable, @unchecked Sendable, V {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	@Instantiable
	public final class Fill2: Instantiable, @unchecked Sendable, P {
	    public init(sBuilder: Instantiator<S>) {
	        self.sBuilder = sBuilder
	    }

	    @Instantiated public let sBuilder: Instantiator<S>
	}

	// module: App package: Shop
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
	"library-value-label-starts-a-generated-name": #"""
	// module: Lib package: Shop

	public protocol V: AnyObject, Sendable {}

	@Instantiable
	public final class Token: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Holder: Instantiable, @unchecked Sendable {
	    public init(token: Token, hole: any V, second: any V) {
	        self.token = token
	        self.hole = hole
	        self.second = second
	    }

	    @Instantiated public let token: Token
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	    @Instantiated(fulfilledByType: "Fill2") public let second: any V
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable, @unchecked Sendable {
	    public init(values_token: Token, first: Holder) {
	        self.values_token = values_token
	        self.first = first
	    }

	    @Instantiated public let values_token: Token
	    @Instantiated public let first: Holder
	}

	// module: App package: Shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, @unchecked Sendable, V {
	    public init(values_token: Token, token: Token?) {
	        self.values_token = values_token
	        self.token = token
	    }

	    @Received public let values_token: Token
	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable
	public final class Fill2: Instantiable, @unchecked Sendable, V {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"library-value-label-is-a-generated-name": #"""
	// module: Lib package: Shop

	public protocol V: AnyObject, Sendable {}

	@Instantiable
	public final class Token: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val0: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val1: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val2: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val3: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val4: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val5: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val6: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val7: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Val8: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable
	public final class Holder: Instantiable, @unchecked Sendable {
	    public init(f0: Val0, f1: Val1, f2: Val2, f3: Val3, f4: Val4, f5: Val5, f6: Val6, f7: Val7, f8: Val8, token: Token, hole: any V, second: any V) {
	        self.f0 = f0
	        self.f1 = f1
	        self.f2 = f2
	        self.f3 = f3
	        self.f4 = f4
	        self.f5 = f5
	        self.f6 = f6
	        self.f7 = f7
	        self.f8 = f8
	        self.token = token
	        self.hole = hole
	        self.second = second
	    }

	    @Instantiated public let f0: Val0
	    @Instantiated public let f1: Val1
	    @Instantiated public let f2: Val2
	    @Instantiated public let f3: Val3
	    @Instantiated public let f4: Val4
	    @Instantiated public let f5: Val5
	    @Instantiated public let f6: Val6
	    @Instantiated public let f7: Val7
	    @Instantiated public let f8: Val8
	    @Instantiated public let token: Token
	    @Instantiated(fulfilledByType: "Fill") public let hole: any V
	    @Instantiated(fulfilledByType: "Fill2") public let second: any V
	}

	@Instantiable(generateDependencyTree: true)
	public final class Lib: Instantiable, @unchecked Sendable {
	    public init(values: Token, first: Holder) {
	        self.values = values
	        self.first = first
	    }

	    @Instantiated public let values: Token
	    @Instantiated public let first: Holder
	}

	// module: App package: Shop
	import Lib

	@Instantiable
	public final class Fill: Instantiable, @unchecked Sendable, V {
	    public init(f0: Val0?, f8: Val8?, values: Token, token: Token?) {
	        self.f0 = f0
	        self.f8 = f8
	        self.values = values
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let f0: Val0?
	    @Received(onlyIfAvailable: true) public let f8: Val8?
	    @Received public let values: Token
	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable
	public final class Fill2: Instantiable, @unchecked Sendable, V {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(lib: Lib) {
	        self.lib = lib
	    }

	    @Instantiated public let lib: Lib
	}
	"""#,
	"value-of-one-route-read-only-if-available": #"""
	// module: Lib package: shop

	public protocol Bow: AnyObject {}

	public protocol Stern: AnyObject {}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Front: Instantiable {
	    public init(bow: any Bow) {
	        self.bow = bow
	    }

	    @Instantiated public let bow: any Bow
	}

	@Instantiable(generateDependencyTree: true)
	public final class Back: Instantiable {
	    public init(stern: any Stern) {
	        self.stern = stern
	    }

	    @Instantiated public let stern: any Stern
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hull: Instantiable {
	    public init(front: Front, back: Back) {
	        self.front = front
	        self.back = back
	    }

	    @Instantiated public let front: Front

	    @Instantiated public let back: Back
	}

	// module: Yard package: shop

	import Lib

	public protocol Lamp: AnyObject {}

	@Instantiable(fulfillingAdditionalTypes: [Bow.self])
	public final class PaintedBow: Instantiable, Bow {
	    public init(mark: Mark, lamp: any Lamp, back: Back) {
	        self.mark = mark
	        self.lamp = lamp
	        self.back = back
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let lamp: any Lamp

	    @Instantiated public let back: Back
	}

	@Instantiable(fulfillingAdditionalTypes: [Stern.self])
	public final class PaintedStern: Instantiable, Stern {
	    public init(lamp: any Lamp) {
	        self.lamp = lamp
	    }

	    @Instantiated public let lamp: any Lamp
	}

	@Instantiable(fulfillingAdditionalTypes: [Lamp.self])
	public final class OilLamp: Instantiable, Lamp {
	    public init(mark: Mark?) {
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Boat: Instantiable {
	    public init(hull: Hull) {
	        self.hull = hull
	    }

	    @Instantiated public let hull: Hull
	}

	// module: App package: shop

	import Lib
	import Yard

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(boat: Boat) {
	        self.boat = boat
	    }

	    @Instantiated public let boat: Boat
	}
	"""#,
	"value-of-one-route-read-only-if-available-bound-above-too": #"""
	// module: Lib package: shop

	public protocol Bow: AnyObject {}

	public protocol Stern: AnyObject {}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Front: Instantiable {
	    public init(bow: any Bow) {
	        self.bow = bow
	    }

	    @Instantiated public let bow: any Bow
	}

	@Instantiable(generateDependencyTree: true)
	public final class Back: Instantiable {
	    public init(stern: any Stern) {
	        self.stern = stern
	    }

	    @Instantiated public let stern: any Stern
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hull: Instantiable {
	    public init(front: Front, back: Back) {
	        self.front = front
	        self.back = back
	    }

	    @Instantiated public let front: Front

	    @Instantiated public let back: Back
	}

	// module: Yard package: shop

	import Lib

	public protocol Lamp: AnyObject {}

	@Instantiable(fulfillingAdditionalTypes: [Bow.self])
	public final class PaintedBow: Instantiable, Bow {
	    public init(mark: Mark, lamp: any Lamp, back: Back) {
	        self.mark = mark
	        self.lamp = lamp
	        self.back = back
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let lamp: any Lamp

	    @Instantiated public let back: Back
	}

	@Instantiable(fulfillingAdditionalTypes: [Stern.self])
	public final class PaintedStern: Instantiable, Stern {
	    public init(lamp: any Lamp) {
	        self.lamp = lamp
	    }

	    @Instantiated public let lamp: any Lamp
	}

	@Instantiable(fulfillingAdditionalTypes: [Lamp.self])
	public final class OilLamp: Instantiable, Lamp {
	    public init(mark: Mark?) {
	        self.mark = mark
	    }

	    @Received(onlyIfAvailable: true) public let mark: Mark?
	}

	@Instantiable(generateDependencyTree: true)
	public final class Boat: Instantiable {
	    public init(mark: Mark, hull: Hull) {
	        self.mark = mark
	        self.hull = hull
	    }

	    @Instantiated public let mark: Mark

	    @Instantiated public let hull: Hull
	}

	// module: App package: shop

	import Lib
	import Yard

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(boat: Boat) {
	        self.boat = boat
	    }

	    @Instantiated public let boat: Boat
	}
	"""#,
]
