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

import Foundation
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Promotion's records path (`DependencyTreeGenerator.promoteMockRoot(_:rootRecord:rows:)`) decides each mock root's promotion from
/// the records of its frozen map, beside the Scope path, which generation reads. The executors' oracle
/// (`MockRootPromotionRecordsChecks`) holds every test to the two agreeing; these cells run each shape promotion treats
/// apart through the pipeline, assert one comparison per mock root, and pin the promotion both paths decide.
struct SafeDIToolMockRootPromotionRecordsTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenTreeReceivesWrapperAndItsInstance() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Dashboard: Instantiable {
			    public init(accountView: AccountView, banner: Banner) {
			        self.accountView = accountView
			        self.banner = banner
			    }

			    @Instantiated let accountView: AccountView
			    @Instantiated let banner: Banner
			}
			""",
			"""
			@Instantiable
			public final class AccountView: Instantiable {
			    public init(userService: LazilyInstantiated<UserService>) { self.userService = userService }
			    @Received let userService: LazilyInstantiated<UserService>
			}
			""",
			"""
			@Instantiable
			public final class Banner: Instantiable {
			    public init(userService: UserService) { self.userService = userService }
			    @Received let userService: UserService
			}
			""",
			"""
			@Instantiable
			public final class UserService: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(promotions == [
			"Dashboard": """
			mock of Dashboard
			own: accountView: AccountView, banner: Banner
			promoted userService: LazilyInstantiated<UserService> -> UserService
			received: userService: LazilyInstantiated<UserService>, userService: UserService
			only if available:
			required: userService: LazilyInstantiated<UserService>, userService: UserService
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenTreeReceivesThreeFormsOfOneLabel() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(first: First, second: Second, third: Third) {
			        self.first = first
			        self.second = second
			        self.third = third
			    }

			    @Instantiated let first: First
			    @Received let second: Second
			    @Received let third: Third
			}
			""",
			"""
			@Instantiable
			public final class First: Instantiable {
			    public init(service: SendableInstantiator<Service>) { self.service = service }
			    @Received let service: SendableInstantiator<Service>
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable {
			    public init(service: Service) { self.service = service }
			    @Received let service: Service
			}
			""",
			"""
			@Instantiable
			public final class Third: Instantiable {
			    public init(service: Instantiator<Service>) { self.service = service }
			    @Received let service: Instantiator<Service>
			}
			""",
			"""
			@Instantiable
			public final class Service: Instantiable, Sendable {
			    public init() {}
			}
			""",
		])
		#expect(promotions == [
			"Root": """
			mock of Root
			own: first: First
			promoted second: Second -> Second
			promoted third: Third -> Third
			promoted service: SendableInstantiator<Service> -> Service
			promoted service: Service -> Service
			promoted service: Instantiator<Service> -> Service
			received: second: Second, service: Instantiator<Service>, service: SendableInstantiator<Service>, service: Service, third: Third
			only if available:
			required: second: Second, service: Instantiator<Service>, service: SendableInstantiator<Service>, service: Service, third: Third
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenMockedTypesAliasProvidesReceiveOfPromotedTree() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(helper: Helper, service: Service, renamedService: Service) {
			        self.helper = helper
			        self.service = service
			        self.renamedService = renamedService
			    }

			    @Received let helper: Helper
			    @Instantiated let service: Service
			    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let renamedService: Service
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(renamedService: Service) { self.renamedService = renamedService }
			    @Received let renamedService: Service
			}
			""",
			"""
			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(promotions == [
			"Root": """
			mock of Root
			own: service: Service, renamedService: Service
			promoted helper: Helper -> Helper
			received: helper: Helper, renamedService: Service
			only if available:
			required: helper: Helper, renamedService: Service
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenCalledPublicMocksBuildDependencyWhenPassedNil() async throws {
		let modules = [
			ModuleFixture(name: "Core", packageName: "shop", swiftFileContentByFilePath: ["CoreTypes.swift": """
			import SafeDI

			public protocol Clock: AnyObject {}

			@Instantiable(fulfillingAdditionalTypes: [Clock.self])
			public final class Meter: Clock, Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public struct Alpha: Instantiable {
			    init(clock: any Clock) { self.clock = clock }
			    @Received public let clock: any Clock
			}

			@Instantiable(generateMock: .public)
			public struct Beta: Instantiable {
			    init(clock: any Clock) { self.clock = clock }
			    @Received public let clock: any Clock
			}
			"""], activeCompilationConditions: ["DEBUG"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["AppTypes.swift": """
			import Core
			import SafeDI

			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(alpha: Alpha, beta: Beta) {
			        self.alpha = alpha
			        self.beta = beta
			    }

			    @Instantiated public let alpha: Alpha
			    @Instantiated public let beta: Beta
			}
			"""], dependencies: ["Core"], activeCompilationConditions: ["DEBUG"]),
		]
		let promotions = try await promotionsByMockedType(of: modules)
		#expect(promotions == [
			"Alpha": """
			mock of Alpha
			own:
			promoted clock: any Clock -> Meter
			received: clock: any Clock
			only if available:
			required: clock: any Clock
			surfaced by public mock calls:
			""",
			"Beta": """
			mock of Beta
			own:
			promoted clock: any Clock -> Meter
			received: clock: any Clock
			only if available:
			required: clock: any Clock
			surfaced by public mock calls:
			""",
			"Screen": """
			mock of Screen
			own: alpha: Alpha, beta: Beta
			promoted clock: (any Clock)? -> Meter
			received: clock: (any Clock)?
			only if available:
			required: clock: (any Clock)?
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenPromotedTreeReceivesWrapperOfForwardedPropertyOnlyIfAvailable() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(user: User, helper: Helper, other: Other) {
			        self.user = user
			        self.helper = helper
			        self.other = other
			    }

			    @Forwarded let user: User
			    @Received let helper: Helper
			    @Received let other: Other
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(user: LazilyInstantiated<User>?) { self.user = user }
			    @Received(onlyIfAvailable: true) let user: LazilyInstantiated<User>?
			}
			""",
			"""
			@Instantiable
			public final class Other: Instantiable {
			    public init(user: User) { self.user = user }
			    @Received let user: User
			}
			""",
			"""
			@Instantiable
			public final class User: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(promotions == [
			"Root": """
			mock of Root
			own:
			promoted helper: Helper -> Helper
			promoted other: Other -> Other
			received: helper: Helper, other: Other, user: LazilyInstantiated<User>?, user: User
			only if available: user: LazilyInstantiated<User>?
			required: helper: Helper, other: Other, user: User
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenPromotionMakesCycleOfInstantiators() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable(generateMock: true)
			public final class First: Instantiable {
			    public init(secondBuilder: Instantiator<Second>) { self.secondBuilder = secondBuilder }
			    @Received let secondBuilder: Instantiator<Second>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Second: Instantiable {
			    public init(thirdBuilder: Instantiator<Third>) { self.thirdBuilder = thirdBuilder }
			    @Received let thirdBuilder: Instantiator<Third>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Third: Instantiable {
			    public init(firstBuilder: Instantiator<First>) { self.firstBuilder = firstBuilder }
			    @Received let firstBuilder: Instantiator<First>
			}
			""",
		])
		#expect(promotions == [
			"First": """
			mock of First
			own:
			promoted secondBuilder: Instantiator<Second> -> Second
			promoted thirdBuilder: Instantiator<Third> -> Third
			promoted firstBuilder: Instantiator<First> -> First
			received: firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>
			only if available:
			required: firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>
			surfaced by public mock calls:
			""",
			"Second": """
			mock of Second
			own:
			promoted thirdBuilder: Instantiator<Third> -> Third
			promoted firstBuilder: Instantiator<First> -> First
			promoted secondBuilder: Instantiator<Second> -> Second
			received: firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>
			only if available:
			required: firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>
			surfaced by public mock calls:
			""",
			"Third": """
			mock of Third
			own:
			promoted firstBuilder: Instantiator<First> -> First
			promoted secondBuilder: Instantiator<Second> -> Second
			promoted thirdBuilder: Instantiator<Third> -> Third
			received: firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>
			only if available:
			required: firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenPromotedTreeRequiresReceiveMockedTypeReceivesOnlyIfAvailable() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(helper: Helper, maybeService: Service?) {
			        self.helper = helper
			        self.maybeService = maybeService
			    }

			    @Received let helper: Helper
			    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) let maybeService: Service?
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(service: Service) { self.service = service }
			    @Received let service: Service
			}
			""",
			"""
			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(promotions == [
			"Root": """
			mock of Root
			own: maybeService: Service?
			promoted helper: Helper -> Helper
			promoted service: Service -> Service
			received: helper: Helper, service: Service
			only if available:
			required: helper: Helper, service: Service
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotion_whenPromotedTreeSpellsReceiveMoreExplicitly() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			public protocol Logger: AnyObject {}

			@Instantiable(fulfillingAdditionalTypes: [Logger.self])
			public final class DefaultLogger: Logger, Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(child: Child) { self.child = child }
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(helper: Helper, logger: Logger) {
			        self.helper = helper
			        self.logger = logger
			    }

			    @Received let helper: Helper
			    @Received let logger: Logger
			}
			""",
			"""
			@Instantiable
			public final class Helper: Instantiable {
			    public init(logger: any Logger) { self.logger = logger }
			    @Received let logger: any Logger
			}
			""",
		])
		#expect(promotions == [
			"Root": """
			mock of Root
			own: child: Child
			promoted helper: Helper -> Helper
			promoted logger: any Logger -> DefaultLogger
			received: helper: Helper, logger: any Logger
			only if available:
			required: helper: Helper, logger: Logger
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotionInOrderTreeFirstReceives_whenTwentyRootsReceiveInOrdersOtherThanLabelOrder() async throws {
		let promotions = try await promotionsByMockedType(of: [
			"""
			@Instantiable public final class Alpha: Instantiable { public init() {} }
			@Instantiable public final class Bravo: Instantiable { public init() {} }
			@Instantiable public final class Charlie: Instantiable { public init() {} }
			@Instantiable public final class Delta: Instantiable { public init() {} }
			@Instantiable public final class Echo: Instantiable { public init() {} }
			@Instantiable public final class Foxtrot: Instantiable { public init() {} }
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen01: Instantiable {
			    public init(foxtrot: Foxtrot, bravo: Bravo, delta: Delta) {
			        self.foxtrot = foxtrot
			        self.bravo = bravo
			        self.delta = delta
			    }

			    @Received let foxtrot: Foxtrot
			    @Received let bravo: Bravo
			    @Received let delta: Delta
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen02: Instantiable {
			    public init(echo: Echo, bravo: Bravo, charlie: Charlie) {
			        self.echo = echo
			        self.bravo = bravo
			        self.charlie = charlie
			    }

			    @Received let echo: Echo
			    @Received let bravo: Bravo
			    @Received let charlie: Charlie
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen03: Instantiable {
			    public init(delta: Delta, bravo: Bravo, foxtrot: Foxtrot) {
			        self.delta = delta
			        self.bravo = bravo
			        self.foxtrot = foxtrot
			    }

			    @Received let delta: Delta
			    @Received let bravo: Bravo
			    @Received let foxtrot: Foxtrot
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen04: Instantiable {
			    public init(charlie: Charlie, delta: Delta, echo: Echo) {
			        self.charlie = charlie
			        self.delta = delta
			        self.echo = echo
			    }

			    @Received let charlie: Charlie
			    @Received let delta: Delta
			    @Received let echo: Echo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen05: Instantiable {
			    public init(bravo: Bravo, delta: Delta, foxtrot: Foxtrot) {
			        self.bravo = bravo
			        self.delta = delta
			        self.foxtrot = foxtrot
			    }

			    @Received let bravo: Bravo
			    @Received let delta: Delta
			    @Received let foxtrot: Foxtrot
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen06: Instantiable {
			    public init(alpha: Alpha, delta: Delta, bravo: Bravo) {
			        self.alpha = alpha
			        self.delta = delta
			        self.bravo = bravo
			    }

			    @Received let alpha: Alpha
			    @Received let delta: Delta
			    @Received let bravo: Bravo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen07: Instantiable {
			    public init(foxtrot: Foxtrot, delta: Delta, bravo: Bravo) {
			        self.foxtrot = foxtrot
			        self.delta = delta
			        self.bravo = bravo
			    }

			    @Received let foxtrot: Foxtrot
			    @Received let delta: Delta
			    @Received let bravo: Bravo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen08: Instantiable {
			    public init(echo: Echo, foxtrot: Foxtrot, alpha: Alpha) {
			        self.echo = echo
			        self.foxtrot = foxtrot
			        self.alpha = alpha
			    }

			    @Received let echo: Echo
			    @Received let foxtrot: Foxtrot
			    @Received let alpha: Alpha
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen09: Instantiable {
			    public init(delta: Delta, foxtrot: Foxtrot, bravo: Bravo) {
			        self.delta = delta
			        self.foxtrot = foxtrot
			        self.bravo = bravo
			    }

			    @Received let delta: Delta
			    @Received let foxtrot: Foxtrot
			    @Received let bravo: Bravo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen10: Instantiable {
			    public init(charlie: Charlie, foxtrot: Foxtrot, echo: Echo) {
			        self.charlie = charlie
			        self.foxtrot = foxtrot
			        self.echo = echo
			    }

			    @Received let charlie: Charlie
			    @Received let foxtrot: Foxtrot
			    @Received let echo: Echo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen11: Instantiable {
			    public init(bravo: Bravo, foxtrot: Foxtrot, delta: Delta) {
			        self.bravo = bravo
			        self.foxtrot = foxtrot
			        self.delta = delta
			    }

			    @Received let bravo: Bravo
			    @Received let foxtrot: Foxtrot
			    @Received let delta: Delta
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen12: Instantiable {
			    public init(alpha: Alpha, bravo: Bravo, charlie: Charlie) {
			        self.alpha = alpha
			        self.bravo = bravo
			        self.charlie = charlie
			    }

			    @Received let alpha: Alpha
			    @Received let bravo: Bravo
			    @Received let charlie: Charlie
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen13: Instantiable {
			    public init(foxtrot: Foxtrot, bravo: Bravo, delta: Delta) {
			        self.foxtrot = foxtrot
			        self.bravo = bravo
			        self.delta = delta
			    }

			    @Received let foxtrot: Foxtrot
			    @Received let bravo: Bravo
			    @Received let delta: Delta
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen14: Instantiable {
			    public init(echo: Echo, bravo: Bravo, charlie: Charlie) {
			        self.echo = echo
			        self.bravo = bravo
			        self.charlie = charlie
			    }

			    @Received let echo: Echo
			    @Received let bravo: Bravo
			    @Received let charlie: Charlie
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen15: Instantiable {
			    public init(delta: Delta, bravo: Bravo, foxtrot: Foxtrot) {
			        self.delta = delta
			        self.bravo = bravo
			        self.foxtrot = foxtrot
			    }

			    @Received let delta: Delta
			    @Received let bravo: Bravo
			    @Received let foxtrot: Foxtrot
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen16: Instantiable {
			    public init(charlie: Charlie, delta: Delta, echo: Echo) {
			        self.charlie = charlie
			        self.delta = delta
			        self.echo = echo
			    }

			    @Received let charlie: Charlie
			    @Received let delta: Delta
			    @Received let echo: Echo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen17: Instantiable {
			    public init(bravo: Bravo, delta: Delta, foxtrot: Foxtrot) {
			        self.bravo = bravo
			        self.delta = delta
			        self.foxtrot = foxtrot
			    }

			    @Received let bravo: Bravo
			    @Received let delta: Delta
			    @Received let foxtrot: Foxtrot
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen18: Instantiable {
			    public init(alpha: Alpha, delta: Delta, bravo: Bravo) {
			        self.alpha = alpha
			        self.delta = delta
			        self.bravo = bravo
			    }

			    @Received let alpha: Alpha
			    @Received let delta: Delta
			    @Received let bravo: Bravo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen19: Instantiable {
			    public init(foxtrot: Foxtrot, delta: Delta, bravo: Bravo) {
			        self.foxtrot = foxtrot
			        self.delta = delta
			        self.bravo = bravo
			    }

			    @Received let foxtrot: Foxtrot
			    @Received let delta: Delta
			    @Received let bravo: Bravo
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen20: Instantiable {
			    public init(echo: Echo, foxtrot: Foxtrot, alpha: Alpha) {
			        self.echo = echo
			        self.foxtrot = foxtrot
			        self.alpha = alpha
			    }

			    @Received let echo: Echo
			    @Received let foxtrot: Foxtrot
			    @Received let alpha: Alpha
			}
			""",

		])
		#expect(promotions == [
			"Screen01": """
			mock of Screen01
			own:
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted bravo: Bravo -> Bravo
			promoted delta: Delta -> Delta
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen02": """
			mock of Screen02
			own:
			promoted echo: Echo -> Echo
			promoted bravo: Bravo -> Bravo
			promoted charlie: Charlie -> Charlie
			received: bravo: Bravo, charlie: Charlie, echo: Echo
			only if available:
			required: bravo: Bravo, charlie: Charlie, echo: Echo
			surfaced by public mock calls:
			""",
			"Screen03": """
			mock of Screen03
			own:
			promoted delta: Delta -> Delta
			promoted bravo: Bravo -> Bravo
			promoted foxtrot: Foxtrot -> Foxtrot
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen04": """
			mock of Screen04
			own:
			promoted charlie: Charlie -> Charlie
			promoted delta: Delta -> Delta
			promoted echo: Echo -> Echo
			received: charlie: Charlie, delta: Delta, echo: Echo
			only if available:
			required: charlie: Charlie, delta: Delta, echo: Echo
			surfaced by public mock calls:
			""",
			"Screen05": """
			mock of Screen05
			own:
			promoted bravo: Bravo -> Bravo
			promoted delta: Delta -> Delta
			promoted foxtrot: Foxtrot -> Foxtrot
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen06": """
			mock of Screen06
			own:
			promoted alpha: Alpha -> Alpha
			promoted delta: Delta -> Delta
			promoted bravo: Bravo -> Bravo
			received: alpha: Alpha, bravo: Bravo, delta: Delta
			only if available:
			required: alpha: Alpha, bravo: Bravo, delta: Delta
			surfaced by public mock calls:
			""",
			"Screen07": """
			mock of Screen07
			own:
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted delta: Delta -> Delta
			promoted bravo: Bravo -> Bravo
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen08": """
			mock of Screen08
			own:
			promoted echo: Echo -> Echo
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted alpha: Alpha -> Alpha
			received: alpha: Alpha, echo: Echo, foxtrot: Foxtrot
			only if available:
			required: alpha: Alpha, echo: Echo, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen09": """
			mock of Screen09
			own:
			promoted delta: Delta -> Delta
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted bravo: Bravo -> Bravo
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen10": """
			mock of Screen10
			own:
			promoted charlie: Charlie -> Charlie
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted echo: Echo -> Echo
			received: charlie: Charlie, echo: Echo, foxtrot: Foxtrot
			only if available:
			required: charlie: Charlie, echo: Echo, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen11": """
			mock of Screen11
			own:
			promoted bravo: Bravo -> Bravo
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted delta: Delta -> Delta
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen12": """
			mock of Screen12
			own:
			promoted alpha: Alpha -> Alpha
			promoted bravo: Bravo -> Bravo
			promoted charlie: Charlie -> Charlie
			received: alpha: Alpha, bravo: Bravo, charlie: Charlie
			only if available:
			required: alpha: Alpha, bravo: Bravo, charlie: Charlie
			surfaced by public mock calls:
			""",
			"Screen13": """
			mock of Screen13
			own:
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted bravo: Bravo -> Bravo
			promoted delta: Delta -> Delta
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen14": """
			mock of Screen14
			own:
			promoted echo: Echo -> Echo
			promoted bravo: Bravo -> Bravo
			promoted charlie: Charlie -> Charlie
			received: bravo: Bravo, charlie: Charlie, echo: Echo
			only if available:
			required: bravo: Bravo, charlie: Charlie, echo: Echo
			surfaced by public mock calls:
			""",
			"Screen15": """
			mock of Screen15
			own:
			promoted delta: Delta -> Delta
			promoted bravo: Bravo -> Bravo
			promoted foxtrot: Foxtrot -> Foxtrot
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen16": """
			mock of Screen16
			own:
			promoted charlie: Charlie -> Charlie
			promoted delta: Delta -> Delta
			promoted echo: Echo -> Echo
			received: charlie: Charlie, delta: Delta, echo: Echo
			only if available:
			required: charlie: Charlie, delta: Delta, echo: Echo
			surfaced by public mock calls:
			""",
			"Screen17": """
			mock of Screen17
			own:
			promoted bravo: Bravo -> Bravo
			promoted delta: Delta -> Delta
			promoted foxtrot: Foxtrot -> Foxtrot
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen18": """
			mock of Screen18
			own:
			promoted alpha: Alpha -> Alpha
			promoted delta: Delta -> Delta
			promoted bravo: Bravo -> Bravo
			received: alpha: Alpha, bravo: Bravo, delta: Delta
			only if available:
			required: alpha: Alpha, bravo: Bravo, delta: Delta
			surfaced by public mock calls:
			""",
			"Screen19": """
			mock of Screen19
			own:
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted delta: Delta -> Delta
			promoted bravo: Bravo -> Bravo
			received: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			only if available:
			required: bravo: Bravo, delta: Delta, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
			"Screen20": """
			mock of Screen20
			own:
			promoted echo: Echo -> Echo
			promoted foxtrot: Foxtrot -> Foxtrot
			promoted alpha: Alpha -> Alpha
			received: alpha: Alpha, echo: Echo, foxtrot: Foxtrot
			only if available:
			required: alpha: Alpha, echo: Echo, foxtrot: Foxtrot
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotionInOrderTreeFirstReceives_whenEachMockedTypeInstantiatesCycleOfInstantiatorsFromAnotherMember() async throws {
		// `First`, `Second` and `Third` instantiate an instantiator of the next, around a cycle, and each receives a value of
		// its own, so each mock's tree receives all three, its own first and then those of the members after it around the
		// cycle. The fold walks the cycle from each member, so each mock root's own list holds what its tree receives in
		// that order, whichever member the cycle was entered from.
		let promotions = try await promotionsByMockedType(of: [
			seamFixtureType(named: "Alpha", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Bravo", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Charlie", isFinalClass: true, declarations: []),
			"""
			@Instantiable(generateMock: true)
			public final class First: Instantiable {
			    public init(charlie: Charlie, secondBuilder: Instantiator<Second>) {
			        self.charlie = charlie
			        self.secondBuilder = secondBuilder
			    }

			    @Received let charlie: Charlie
			    @Instantiated let secondBuilder: Instantiator<Second>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Second: Instantiable {
			    public init(alpha: Alpha, thirdBuilder: Instantiator<Third>) {
			        self.alpha = alpha
			        self.thirdBuilder = thirdBuilder
			    }

			    @Received let alpha: Alpha
			    @Instantiated let thirdBuilder: Instantiator<Third>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Third: Instantiable {
			    public init(bravo: Bravo, firstBuilder: Instantiator<First>) {
			        self.bravo = bravo
			        self.firstBuilder = firstBuilder
			    }

			    @Received let bravo: Bravo
			    @Instantiated let firstBuilder: Instantiator<First>
			}
			""",
		])
		#expect(promotions == [
			"First": """
			mock of First
			own: secondBuilder: Instantiator<Second>
			promoted charlie: Charlie -> Charlie
			promoted alpha: Alpha -> Alpha
			promoted bravo: Bravo -> Bravo
			received: alpha: Alpha, bravo: Bravo, charlie: Charlie
			only if available:
			required: alpha: Alpha, bravo: Bravo, charlie: Charlie
			surfaced by public mock calls:
			""",
			"Second": """
			mock of Second
			own: thirdBuilder: Instantiator<Third>
			promoted alpha: Alpha -> Alpha
			promoted bravo: Bravo -> Bravo
			promoted charlie: Charlie -> Charlie
			received: alpha: Alpha, bravo: Bravo, charlie: Charlie
			only if available:
			required: alpha: Alpha, bravo: Bravo, charlie: Charlie
			surfaced by public mock calls:
			""",
			"Third": """
			mock of Third
			own: firstBuilder: Instantiator<First>
			promoted bravo: Bravo -> Bravo
			promoted charlie: Charlie -> Charlie
			promoted alpha: Alpha -> Alpha
			received: alpha: Alpha, bravo: Bravo, charlie: Charlie
			only if available:
			required: alpha: Alpha, bravo: Bravo, charlie: Charlie
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func promoteMockRoot_decidesScopePathsPromotionInOrderTreeFirstReceives_whenOnlyFillOfCalledPublicMockReceivesValue() async throws {
		// `Root`'s mock calls `Outer`'s public mock, whose place inside the fill of `Inner`'s `service` `App` fills with
		// `LiveGadget`, which receives `token`: only that fill's tree receives it, so the order meets it last, in the fill.
		func publicMockType(named name: String, declarations: [String]) -> String {
			seamFixtureType(named: name, declarations: declarations)
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
				.replacingOccurrences(of: "    public init(", with: "    package init(")
		}
		func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
			seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
		}
		let feature = [
			"public protocol Service {}\npublic protocol Gadget {}",
			seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Model", declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Page", declarations: ["@Instantiated public let token: Token", "@Instantiated public let model: Model"]),
			publicMockType(named: "Inner", declarations: ["@Instantiated public let page: Page", "@Instantiated public let model: Model"]),
		]
		let middle = [
			fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
			publicMockType(named: "Outer", declarations: ["@Instantiated public let inner: Inner"]),
		]
		let app = [
			fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let token: Token"]),
			seamFixtureType(named: "Root", declarations: ["@Instantiated public let outer: Outer"])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
		]
		let promotions = try await promotionsByMockedType(of: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		])
		#expect(promotions == [
			"Inner": """
			mock of Inner
			own: page: Page, model: Model
			received:
			only if available:
			required:
			surfaced by public mock calls:
			""",
			"Outer": """
			mock of Outer
			own: inner: Inner
			received:
			only if available:
			required:
			surfaced by public mock calls:
			""",
			"Root": """
			mock of Root
			own: outer: Outer
			promoted token: Token -> Token
			received: token: Token
			only if available:
			required: token: Token
			surfaced by public mock calls:
			""",
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func promoteMockRoot_ordersPromotedChildrenInWorkThatDoesNotGrowWithChain_whenChainBeneathTwoMockRootsGrows() async throws {
		// Two mock roots each instantiate the first link of a chain of `length` links, whose last link receives `service`,
		// so each root promotes `service` and finds where its tree first receives it at the chain's end. The order reads,
		// for each root, the list the fold made of its own record and of the record it builds `service` from: one property,
		// however long the chain, where a walk of the records read every link for each root. The fold reads each record of
		// the map once, with its lists and children, so its work grows with the chain, linearly.
		var orderingWorkByLength = [Int: [Int]]()
		var foldingWorkByLength = [Int: [Int]]()
		for length in [16, 64, 256] {
			var types = [
				seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
			]
			for root in 1...2 {
				types.append("""
				@Instantiable(generateMock: true)
				public final class Screen\(root): Instantiable {
				    public init(link0: Link0) { self.link0 = link0 }
				    @Instantiated let link0: Link0
				}
				""")
			}
			for link in 0..<length {
				let declarations = link + 1 < length ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : ["@Received let service: Service"]
				types.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let work = try await promotionWork(of: types)
			orderingWorkByLength[length] = work[.orderingPromotedChildren, default: []]
			foldingWorkByLength[length] = work[.foldingPromotionRecordFacts, default: []]
		}
		#expect(orderingWorkByLength == [16: [1, 1], 64: [1, 1], 256: [1, 1]])
		// Three reads for each screen and each link but the last (its dependency, its child, and its child's list of one
		// property), and one for the last link's dependency: 3 × (length + 1) + 1. Then the tree holdings: one for each of
		// the length + 3 records (two screens, the links, the service) and one for each of the length + 1 edges between
		// them: 2 × (length + 2). Then whether a call under another mock condition is in a record's tree or its fills, and
		// whether a hole's site is: one for each of the length + 3 records for each, and none for an edge, since no record
		// holds such a call or a hole: 2 × (length + 3). Together 7 × length + 14.
		#expect(foldingWorkByLength == [16: [7 * 16 + 14], 64: [7 * 64 + 14], 256: [7 * 256 + 14]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mockScopes_foldsOnlyItsOwnMap_whenModuleOnlySeesAnotherModulesPublicMock() async throws {
		// `Library` declares the public mock `Widget`, whose tree holds a hole, and `App` declares a screen that builds it.
		// `Library` folds its map and the map with holes its public mock is built from. `App` has no public mock of its own,
		// so it folds its own map alone: the map with holes serves only the public mocks that are mock roots of the module.
		let workLog = GenerationWorkLog(of: [.foldingPromotionRecordFacts])
		try await GenerationWork.$observer.withValue(workLog.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Library", packageName: "App", swiftFileContent: [
						"public protocol Gizmo {}",
						"""
						@Instantiable(generateMock: .public)
						public final class Widget: Instantiable {
						    public init(gizmo: any Gizmo) { self.gizmo = gizmo }
						    @Instantiated let gizmo: any Gizmo
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
						"""
						import Library

						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(widget: Widget) { self.widget = widget }
						    @Instantiated let widget: Widget
						}
						""",
					], dependencies: ["Library"]),
				],
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
		var folds = [Int]()
		for work in workLog.recorded where work.step == .foldingPromotionRecordFacts {
			folds.append(work.elementCount)
		}
		// `Library`'s two maps, then `App`'s own; folding `App`'s map with holes too made a fourth of 11.
		#expect(folds == [4, 4, 11])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The promotion both paths decide for each mock root of a run over `swiftFileContent`, by mocked type.
	@inline(never)
	@_optimize(none)
	private mutating func promotionsByMockedType(of swiftFileContent: [String]) async throws -> [String: String] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootPromotionComparison.self)
		_ = try await MockRootPromotionObservation.$comparesRecords.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: swiftFileContent,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		return await Self.promotionsByMockedType(of: comparisons)
	}

	/// The promotion both paths decide for each mock root of a run over `modules`, each generated per module from the
	/// module info of those it depends on, by module and mocked type.
	@inline(never)
	@_optimize(none)
	private mutating func promotionsByMockedType(of modules: [ModuleFixture]) async throws -> [String: String] {
		let (comparisons, continuation) = AsyncStream.makeStream(of: MockRootPromotionComparison.self)
		_ = try await MockRootPromotionObservation.$comparesRecords.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		return await Self.promotionsByMockedType(of: comparisons)
	}

	/// The work each counted step of promotion's records path did over `swiftFileContent`, in the order the steps ran.
	@inline(never)
	@_optimize(none)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func promotionWork(of swiftFileContent: [String]) async throws -> [GenerationWork.Step: [Int]] {
		let workLog = GenerationWorkLog(of: [.orderingPromotedChildren, .foldingPromotionRecordFacts])
		_ = try await GenerationWork.$observer.withValue(workLog.observer) {
			try await executeSafeDIToolTest(
				swiftFileContent: swiftFileContent,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
		var workByStep = [GenerationWork.Step: [Int]]()
		for work in workLog.recorded where work.step == .orderingPromotedChildren || work.step == .foldingPromotionRecordFacts {
			workByStep[work.step, default: []].append(work.elementCount)
		}
		return workByStep
	}

	/// The promotion both paths decide for each mock root `comparisons` compares, by mocked type, recording an issue for a
	/// root whose two promotions differ, on its two paths or in two modules. A module that calls a mock whose plan its
	/// file leaves out works that mock out itself.
	private static func promotionsByMockedType(of comparisons: AsyncStream<MockRootPromotionComparison>) async -> [String: String] {
		var promotions = [String: String]()
		for await comparison in comparisons {
			#expect((promotions[comparison.mockedType] ?? comparison.records) == comparison.records)
			#expect(comparison.records == comparison.scopes)
			promotions[comparison.mockedType] = comparison.records
		}
		return promotions
	}
}
