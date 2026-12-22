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
]
