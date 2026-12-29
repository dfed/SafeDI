import Testing
@testable import SafeDIToolTestSupport

/// Apps in which one name, function or level of a module’s generated code stands for two things, or serves two mocks. The
/// tests of `SafeDIToolMockSharedNamesReleasedValueTests` compare what they build with published SafeDI 2.4.6.
extension MockLibraryTypesApplication {
	/// Only `Rug`, whose mock another module calls, leaves its place to the caller of `Screen.mock`. `Sorter`, beneath another called
	/// mock, holds a type with the same place and builds what fills it itself.
	static let placeOfCalledMockBesideTypeThatBuildsItItself = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Shading { var isPassed: Bool { get } }
			@Instantiable
			public struct Shared: Instantiable {
			    public init(shade: any Shading) { self.shade = shade }
			    @Instantiated public let shade: any Shading
			}

			@Instantiable(generateMock: .public)
			public struct Rug: Instantiable {
			    init(shade: any Shading) { self.shade = shade }
			    @Instantiated public let shade: any Shading
			}
			"""#),
			Module(name: "Brand", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Shading.self])
			public struct Shade: Shading, Instantiable {
			    public init() {}
			    public var isPassed: Bool { false }
			}

			@Instantiable
			public final class Sorter: Instantiable {
			    public init(shared: Shared, panelBuilder: Instantiator<Panel>) {
			        self.shared = shared
			        self.panelBuilder = panelBuilder
			    }
			    @Instantiated public let shared: Shared
			    @Received public let panelBuilder: Instantiator<Panel>
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(sorterBuilder: Instantiator<Sorter>) { self.sorterBuilder = sorterBuilder }
			    @Received public let sorterBuilder: Instantiator<Sorter>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit", "Brand"], types: #"""
			import Kit
			import Brand

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(panelBuilder: Instantiator<Panel>, sorterBuilder: Instantiator<Sorter>, rug: Rug) {
			        self.panelBuilder = panelBuilder
			        self.sorterBuilder = sorterBuilder
			        self.rug = rug
			    }
			    @Instantiated public let panelBuilder: Instantiator<Panel>
			    @Instantiated public let sorterBuilder: Instantiator<Sorter>
			    @Instantiated public let rug: Rug
			}
			"""#),
		],
		program: { _ in #"""
		struct Fixed: Shading { var isPassed: Bool { true } }
		let screen = Screen.mock(shadingBuilder: { Fixed() })
		print("rug:", screen.rug.shade.isPassed)
		print("sorter:", screen.sorterBuilder.instantiate().shared.shade.isPassed)
		print("panel’s sorter:", screen.panelBuilder.instantiate().sorterBuilder.instantiate().shared.shade.isPassed)
		"""# },
	)

	/// Two mocks hold one type as itself and as its protocol, which its two own functions, a construction and a mock, return.
	static let sharedTypeBuiltAsItselfAndAsItsProtocol = Self(
		modules: [
			Module(name: "App", dependencies: [], types: #"""
			public protocol ServiceProtocol { var origin: Int { get } }

			@Instantiable
			public final class Client: Instantiable {
			    public init() {}
			}

			public final class Service: ServiceProtocol {
			    public init(origin: Int) { self.origin = origin }
			    public let origin: Int
			}

			@Instantiable(fulfillingAdditionalTypes: [ServiceProtocol.self], generateMock: true, customMockName: "preview")
			extension Service: Instantiable {
			    public static func instantiate(client: Client, number: Int = 1) -> Service { Service(origin: 100 + number) }
			    public static func preview(client: Client, number: Int = 2) -> any ServiceProtocol { Service(origin: 200 + number) }
			}

			@Instantiable
			public final class HolderA: Instantiable {
			    public init(service: Service) { self.service = service }
			    @Instantiated let service: Service
			}

			@Instantiable
			public final class HolderB: Instantiable {
			    public init(service: any ServiceProtocol) { self.service = service }
			    @Instantiated let service: any ServiceProtocol
			}

			@Instantiable(generateMock: true)
			public final class ScreenOne: Instantiable {
			    public init(client: Client, a: HolderA, b: HolderB) {
			        self.client = client
			        self.a = a
			        self.b = b
			    }
			    @Instantiated let client: Client
			    @Instantiated let a: HolderA
			    @Instantiated let b: HolderB
			}

			@Instantiable(generateMock: true)
			public final class ScreenTwo: Instantiable {
			    public init(client: Client, a: HolderA, b: HolderB) {
			        self.client = client
			        self.a = a
			        self.b = b
			    }
			    @Instantiated let client: Client
			    @Instantiated let a: HolderA
			    @Instantiated let b: HolderB
			}
			"""#),
		],
		program: { _ in #"""
		let one = ScreenOne.mock()
		let two = ScreenTwo.mock()
		print("one:", one.a.service.origin, one.b.service.origin)
		print("two:", two.a.service.origin, two.b.service.origin)
		"""# },
	)

	/// Two mocks each hold a `service` that nothing provides, each named by another type that doesn’t exist.
	static let unprovidedServicesNamedApartInTwoMocks = Self(
		modules: [
			Module(name: "App", dependencies: [], types: #"""
			public protocol Service {}
			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Alpha: Instantiable {
			    public init(row: AlphaRow) { self.row = row }
			    @Instantiated let row: AlphaRow
			}

			@Instantiable
			public final class AlphaRow: Instantiable {
			    public init(service: any Service) { self.service = service }
			    @Instantiated(fulfilledByType: "FirstService") let service: any Service
			}

			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Beta: Instantiable {
			    public init(row: BetaRow) { self.row = row }
			    @Instantiated let row: BetaRow
			}

			@Instantiable
			public final class BetaRow: Instantiable {
			    public init(service: any Service) { self.service = service }
			    @Instantiated(fulfilledByType: "SecondService") let service: any Service
			}
			"""#),
		],
		program: { _ in #"""
		struct Local: Service { let name: String }
		print("alpha:", (Alpha.mock(firstService_ServiceBuilder: { Local(name: "first") }).row.service as! Local).name)
		print("beta:", (Beta.mock(secondService_ServiceBuilder: { Local(name: "second") }).row.service as! Local).name)
		"""# },
	)

	/// The names of the wrappers that a mock makes of two values it takes are looked for among nine types beneath it, one of
	/// which declares the name of one wrapper for a value of its own.
	static let nameOfMocksWrapperDeclaredByOneOfNineTypes = Self(
		modules: [
			Module(name: "App", dependencies: [], types: #"""
			public final class Lamp { public init() {} }
			public final class Fan { public init() {} }
			@Instantiable
			public final class Rug: Instantiable { public init() {} }
			@Instantiable(generateMock: true)
			public final class Home: Instantiable {
			    public init(hall: Hall, \#((1...8).map { "room\($0): Room\($0)" }.joined(separator: ", "))) { self.hall = hall; \#((1...8).map { "self.room\($0) = room\($0)" }.joined(separator: "; ")) }
			    @Instantiated let hall: Hall
			\#((1...8).map { "    @Instantiated let room\($0): Room\($0)" }.joined(separator: "\n"))
			}

			@Instantiable
			public final class Hall: Instantiable {
			    public init(lamp: LazilyInstantiated<Lamp>, fan: LazilyInstantiated<Fan>, lamp_lazilyInstantiated: Rug) { self.lamp = lamp; self.fan = fan; self.lamp_lazilyInstantiated = lamp_lazilyInstantiated }
			    @Received let lamp: LazilyInstantiated<Lamp>
			    @Received let fan: LazilyInstantiated<Fan>
			    @Instantiated let lamp_lazilyInstantiated: Rug
			}

			\#((1...8).map { """
			@Instantiable
			public final class Room\($0): Instantiable {
			    public init(rug_\($0): Rug) { self.rug_\($0) = rug_\($0) }
			    @Instantiated let rug_\($0): Rug
			}
			""" }.joined(separator: "\n\n"))
			"""#),
		],
		program: { _ in #"""
		let lamp = Lamp()
		let fan = Fan()
		let hall = Home.mock(fan: fan, lamp: lamp).hall
		print("lamp:", hall.lamp.instance === lamp)
		print("fan:", hall.fan.instance === fan)
		"""# },
	)

	/// Two libraries that a third calls each hand its one place a value of their own.
	static let twoLibrariesWhoseFillsTakeTheirOwnValue = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			public protocol Place: AnyObject {}
			public final class A { public init() {} }
			public final class B { public init() {} }
			public final class C { public init() {} }
			@Instantiable
			public final class Token: Instantiable { public init() {} }

			@Instantiable(generateDependencyTree: true)
			public final class First: Instantiable {
			    public init(a: A, place: any Place) {
			        self.a = a
			        self.place = place
			    }
			    @Forwarded public let a: A
			    @Instantiated public let place: any Place
			}

			@Instantiable(generateDependencyTree: true)
			public final class Second: Instantiable {
			    public init(b: B, place: any Place) {
			        self.b = b
			        self.place = place
			    }
			    @Forwarded public let b: B
			    @Instantiated public let place: any Place
			}

			@Instantiable(generateDependencyTree: true)
			public final class Home: Instantiable {
			    public init(a: A, b: B, c: C, token1: Token, token2: Token, token3: Token, token4: Token, token5: Token, token6: Token, token7: Token, firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>, place: any Place) {
			        self.a = a; self.b = b; self.c = c
			        self.token1 = token1; self.token2 = token2; self.token3 = token3; self.token4 = token4; self.token5 = token5; self.token6 = token6; self.token7 = token7
			        self.firstBuilder = firstBuilder; self.secondBuilder = secondBuilder; self.place = place
			    }
			    @Forwarded public let a: A
			    @Forwarded public let b: B
			    @Forwarded public let c: C
			    @Instantiated public let token1: Token
			    @Instantiated public let token2: Token
			    @Instantiated public let token3: Token
			    @Instantiated public let token4: Token
			    @Instantiated public let token5: Token
			    @Instantiated public let token6: Token
			    @Instantiated public let token7: Token
			    @Instantiated public let firstBuilder: Instantiator<First>
			    @Instantiated public let secondBuilder: Instantiator<Second>
			    @Instantiated public let place: any Place
			}
			"""#),
			Module(name: "App", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Place.self])
			public final class Fill: Instantiable, Place {
			    public init(a: A, b: B, c: C) {
			        self.a = a
			        self.b = b
			        self.c = c
			    }
			    @Received public let a: A
			    @Received public let b: B
			    @Received public let c: C
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(homeBuilder: Instantiator<Home>) { self.homeBuilder = homeBuilder }
			    @Instantiated public let homeBuilder: Instantiator<Home>
			}
			"""#),
		],
		program: { _ in #"""
		let (a, b, c, ownA, ownB) = (A(), B(), C(), A(), B())
		let home = Root().homeBuilder.instantiate((a: a, b: b, c: c))
		let first = home.firstBuilder.instantiate(ownA).place as! Fill
		let second = home.secondBuilder.instantiate(ownB).place as! Fill
		print("first:", first.a === ownA, first.b === b, first.c === c)
		print("second:", second.a === a, second.b === ownB, second.c === c)
		"""# },
	)

	/// How a type that two mocks share holds the one beneath it.
	enum SharedTypeForm: CaseIterable {
		case value
		case builder
		case lazy

		var type: String {
			switch self {
			case .value: "A"
			case .builder: "Instantiator<A>"
			case .lazy: "LazilyInstantiated<A>"
			}
		}

		var opening: String {
			switch self {
			case .value: ""
			case .builder: ".instantiate()"
			case .lazy: ".instance"
			}
		}
	}

	/// Two mocks share the types beneath them, down to an actor or a class whose own `mock` takes a builder that neither provides.
	static func sharedTypeWhoseOwnMockTakesBuilder(declaredAs declaration: String, heldAs form: SharedTypeForm, order: PropertyOrder) -> Self {
		Self(
			modules: [
				Module(name: "App", dependencies: [], types: #"""
				@Instantiable
				public \#(declaration) {
				    public init(xBuilder: Instantiator<X>, c: C) {
				        self.xBuilder = xBuilder
				        self.c = c
				    }
				    @Received let xBuilder: Instantiator<X>
				    @Instantiated let c: C
				    public static func mock(\#(order.arranged("xBuilder: Instantiator<X>", "c: C"))) -> A { A(xBuilder: Instantiator { X() }, c: c) }
				}

				@Instantiable
				public final class X: Instantiable, @unchecked Sendable {
				    public init() {}
				}

				@Instantiable
				public final class C: Instantiable, @unchecked Sendable {
				    public init() {}
				}

				@Instantiable
				public final class H: Instantiable, @unchecked Sendable {
				    public init(a: \#(form.type)) { self.a = a }
				    @Instantiated public let a: \#(form.type)
				}

				@Instantiable
				public final class M: Instantiable, @unchecked Sendable {
				    public init(h: H) { self.h = h }
				    @Instantiated public let h: H
				}

				@Instantiable(generateMock: true)
				public final class P1: Instantiable, @unchecked Sendable {
				    public init(m: M) { self.m = m }
				    @Instantiated public let m: M
				}

				@Instantiable(generateMock: true)
				public final class P2: Instantiable, @unchecked Sendable {
				    public init(m: M) { self.m = m }
				    @Instantiated public let m: M
				}
				"""#),
			],
			program: { _ in #"""
			print("one:", type(of: P1.mock().m.h.a\#(form.opening)))
			print("two:", type(of: P2.mock().m.h.a\#(form.opening)))
			"""# },
		)
	}

	/// The mocked type’s loop holds a type whose function takes a parameter named by a keyword.
	static let membersNamedByKeywordsInLoop = Self(
		modules: [
			Module(name: "App", dependencies: [], types: #"""
			@Instantiable
			public struct Kind: Instantiable, Sendable {
			    public init() {
			        self.init(name: "own")
			    }
			    public init(name: String) {
			        self.name = name
			    }
			    public let name: String
			}
			public struct Gadget {
			    let kind: Kind
			}

			@Instantiable
			extension Gadget: Instantiable {
			    public static func instantiate(self: Kind) -> Gadget {
			        Gadget(kind: `self`)
			    }
			}

			@Instantiable(generateMock: .public)
			public final class A: Instantiable, @unchecked Sendable {
			    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }
			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let cBuilder: Instantiator<C>
			}

			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, gadget: Gadget) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			        self.gadget = gadget
			    }
			    @Received public let aBuilder: Instantiator<A>
			    @Received public let cBuilder: Instantiator<C>
			    @Instantiated public let gadget: Gadget
			}

			@Instantiable
			public final class C: Instantiable, @unchecked Sendable {
			    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
			    @Received public let bBuilder: Instantiator<B>
			}
			"""#),
		],
		program: { _ in #"""
		func name(_ mock: A) -> String { mock.cBuilder.instantiate().bBuilder.instantiate().gadget.kind.name }
		print("default:", name(A.mock()))
		print("passed:", name(A.mock(self: Kind(name: "the test’s"))))
		print("set:", name(A.mock(safeDIOverrides: .init(self: { Kind(name: "the entry’s") }))))
		"""# },
	)

	/// A label as a declaration spells it, and as an argument does.
	struct Label: CustomTestStringConvertible {
		let declared: String
		let argument: String

		var testDescription: String {
			declared
		}

		static let plain = Self(declared: "bBuilder", argument: "bBuilder")
		static let defaultKeyword = Self(declared: "`default`", argument: "default")
		static let initializer = Self(declared: "`init`", argument: "init")
		static let rawIdentifier = Self(declared: "`first kind`", argument: "`first kind`")
		static let selfType = Self(declared: "`Self`", argument: "Self")
		static let metatype = Self(declared: "`Type`", argument: "Type")
	}

	/// The public mock on this loop takes a builder itself, which its overrides leave out, beside a member of the loop. Swift reads
	/// some of the labels as keywords.
	static func publicMockTakingBuilder(labeled builder: Label, besideMemberLabeled member: Label) -> Self {
		Self(
			modules: [
				Module(name: "App", dependencies: [], types: #"""
				@Instantiable
				public struct Kind: Instantiable, Sendable {
				    public init() {
				        self.init(name: "own")
				    }
				    public init(name: String) {
				        self.name = name
				    }
				    public let name: String
				}

				@Instantiable(generateMock: .public)
				public final class A: Instantiable, @unchecked Sendable {
				    public init(\#(builder.declared): Instantiator<B>, \#(member.declared): Kind) {
				        self.\#(builder.declared) = \#(builder.declared)
				        self.\#(member.declared) = \#(member.declared)
				    }
				    @Received public let \#(builder.declared): Instantiator<B>
				    @Instantiated public let \#(member.declared): Kind
				}

				@Instantiable
				public final class B: Instantiable, @unchecked Sendable {
				    public convenience init(aBuilder: Instantiator<A>) {
				        self.init(aBuilder: aBuilder, name: "made")
				    }
				    public init(aBuilder: Instantiator<A>, name: String) {
				        self.aBuilder = aBuilder
				        self.name = name
				    }
				    @Received public let aBuilder: Instantiator<A>
				    public let name: String
				}
				"""#),
			],
			program: { _ in #"""
			func names(_ mock: A) -> String {
				let b = mock.\#(builder.declared).instantiate()
				return "\(mock.\#(member.declared).name), \(b.name), \(b.aBuilder.instantiate().\#(builder.declared).instantiate().name)"
			}
			let entry = A.SafeDIOverrides(\#(member.argument): { Kind(name: "the test’s") }, \#(builder.argument): { B(aBuilder: $0, name: "the entry’s") })
			let ends = Instantiator<A> { fatalError("Nobody opens this builder.") }
			print("own:", names(A.mock()))
			print("set:", names(A.mock(safeDIOverrides: entry)))
			print("passed:", A.mock(\#(builder.argument): Instantiator<B> { B(aBuilder: ends, name: "passed") }, safeDIOverrides: entry).\#(builder.declared).instantiate().name)
			"""# },
		)
	}

	/// The same loop, whose builder is received under the label `self` by a type that the mocked type builds. No type can receive that
	/// label in an initializer.
	static let publicMockTakingBuilderLabeledSelf = Self(
		modules: [
			Module(name: "App", dependencies: [], types: #"""
			@Instantiable
			public struct Kind: Instantiable, Sendable {
			    public init() {
			        self.init(name: "own")
			    }
			    public init(name: String) {
			        self.name = name
			    }
			    public let name: String
			}

			public struct Gadget {
			    public let kind: Kind
			    public let builder: Instantiator<B>
			}

			@Instantiable
			extension Gadget: Instantiable {
			    public static func instantiate(self: Instantiator<B>, kind: Kind) -> Gadget {
			        Gadget(kind: kind, builder: `self`)
			    }
			}

			@Instantiable(generateMock: .public)
			public final class A: Instantiable, @unchecked Sendable {
			    public init(gadget: Gadget, kind: Kind) {
			        self.gadget = gadget
			        self.kind = kind
			    }
			    @Instantiated public let gadget: Gadget
			    @Instantiated public let kind: Kind
			}

			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public convenience init(aBuilder: Instantiator<A>) {
			        self.init(aBuilder: aBuilder, name: "made")
			    }
			    public init(aBuilder: Instantiator<A>, name: String) {
			        self.aBuilder = aBuilder
			        self.name = name
			    }
			    @Received public let aBuilder: Instantiator<A>
			    public let name: String
			}
			"""#),
		],
		program: { _ in #"""
		func names(_ mock: A) -> String {
			let b = mock.gadget.builder.instantiate()
			return "\(mock.gadget.kind.name), \(b.name), \(b.aBuilder.instantiate().gadget.builder.instantiate().name)"
		}
		let entry = A.SafeDIOverrides(kind: { Kind(name: "the test’s") }, self: { B(aBuilder: $0, name: "the entry’s") })
		let ends = Instantiator<A> { fatalError("Nobody opens this builder.") }
		print("own:", names(A.mock()))
		print("set:", names(A.mock(safeDIOverrides: entry)))
		print("passed:", A.mock(self: Instantiator<B> { B(aBuilder: ends, name: "passed") }, safeDIOverrides: entry).gadget.builder.instantiate().name)
		"""# },
	)

	/// `Harbor` fills a place that stands beneath `Queue`, a public mock that forwards a value the place doesn’t hold, on a loop
	/// through `Harbor` itself.
	static let libraryPlaceBeneathCalledMockThatForwardsValue = Self(
		modules: [
			Module(name: "Drawing", dependencies: [], types: #"""
			public protocol Beacon {}
			public protocol Detecting: Sendable {}
			public struct Token: Sendable { public init() {} }

			@Instantiable(generateDependencyTree: true)
			public final class Loader: Instantiable, Sendable {
			    public init(firstBuilder: SendableInstantiator<Editor>, secondBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>) {
			        self.firstBuilder = firstBuilder
			        self.secondBuilder = secondBuilder
			        self.queueBuilder = queueBuilder
			    }
			    @Instantiated let firstBuilder: SendableInstantiator<Editor>
			    @Instantiated let secondBuilder: SendableInstantiator<Editor>
			    @Instantiated let queueBuilder: SendableInstantiator<Queue>
			}

			@Instantiable
			public final class Editor: Instantiable {
			    public init(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, againBuilder: SendableInstantiator<Loader>) {
			        self.firstBuilder = firstBuilder
			        self.queueBuilder = queueBuilder
			        self.againBuilder = againBuilder
			    }
			    @Received let firstBuilder: SendableInstantiator<Editor>
			    @Received let queueBuilder: SendableInstantiator<Queue>
			    @Instantiated let againBuilder: SendableInstantiator<Loader>
			}

			@Instantiable
			public final class Shelf: Instantiable {
			    public init(harbor: any Beacon) { self.harbor = harbor }
			    @Instantiated let harbor: any Beacon
			}

			@Instantiable(generateMock: .public)
			public final class Queue: Instantiable {
			    init(token: Token, shelfBuilder: SendableInstantiator<Shelf>) {
			        self.token = token
			        self.shelfBuilder = shelfBuilder
			    }
			    @Forwarded let token: Token
			    @Instantiated let shelfBuilder: SendableInstantiator<Shelf>
			}
			"""#),
			Module(name: "App", dependencies: ["Drawing"], types: #"""
			import Drawing

			@Instantiable(fulfillingAdditionalTypes: [Beacon.self], generateMock: .public)
			public final class Harbor: Beacon, Instantiable {
			    public init(leftBuilder: Instantiator<Left0>) { self.leftBuilder = leftBuilder }
			    @Instantiated let leftBuilder: Instantiator<Left0>
			}

			@Instantiable
			public final class Left0: Instantiable {
			    public init(loaderBuilder: SendableInstantiator<Loader>, detecting: (any Detecting)?) {
			        self.loaderBuilder = loaderBuilder
			        self.detecting = detecting
			    }
			    @Instantiated let loaderBuilder: SendableInstantiator<Loader>
			    @Instantiated(onlyIfAvailable: true) let detecting: (any Detecting)?
			}
			"""#),
		],
		program: { _ in #"""
		let harbor = Harbor.mock()
		let loader = harbor.leftBuilder.instantiate().loaderBuilder.instantiate()
		let shelf = loader.queueBuilder.instantiate(Token()).shelfBuilder.instantiate()
		print("shelf:", type(of: shelf.harbor))
		print("next:", type(of: (shelf.harbor as! Harbor).leftBuilder.instantiate().loaderBuilder.instantiate()))
		"""# },
	)

	/// Two called mocks have the same place, one as a lazy value and one as a builder.
	static let placeHeldLazilyByOneMockAndAsBuilderByAnother = Self(
		modules: [
			Module(name: "Kit", dependencies: [], types: #"""
			open class Hole {
			    public init(isPassed: Bool) { self.isPassed = isPassed }
			    public let isPassed: Bool
			}

			extension Hole: Instantiable {}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    public init(hole: LazilyInstantiated<Hole>) { self.hole = hole }
			    @Instantiated public let hole: LazilyInstantiated<Hole>
			}

			@Instantiable(generateMock: .public)
			public final class PanelTwin: Instantiable {
			    init(holeBuilder: Instantiator<Hole>) { self.holeBuilder = holeBuilder }
			    @Instantiated public let holeBuilder: Instantiator<Hole>
			}
			"""#),
			Module(name: "Feature", dependencies: ["Kit"], types: #"""
			import Kit

			@Instantiable(fulfillingAdditionalTypes: [Hole.self], conformsElsewhere: true)
			public final class RealHole: Hole {
			    public init() { super.init(isPassed: false) }
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(panel: Panel, twin: PanelTwin) {
			        self.panel = panel
			        self.twin = twin
			    }
			    @Instantiated public let panel: Panel
			    @Instantiated public let twin: PanelTwin
			}
			"""#),
		],
		program: { _ in #"""
		let screen = Screen.mock()
		print("lazy:", type(of: screen.panel.hole.instance))
		print("built:", type(of: screen.twin.holeBuilder.instantiate()))
		"""# },
	)

	/// `Shelf`’s mock belongs to `Library` and takes no overrides. `Cover`, which fills its place, holds the `roomBuilder` of its
	/// round and opens another `Shelf`, so no closure of `Room.mock` can stand in for the call either: a test sets nothing for
	/// `shelfBuilder`, and what it passes is all that comes before the mock’s own.
	static let loopThroughCalledMockThatNothingOverrides = Self(
		modules: [
			Module(name: "Library", dependencies: [], types: #"""
			public protocol Page {}

			@Instantiable(generateDependencyTree: true, generateMock: .public)
			public final class Shelf: Instantiable {
			    init(pageBuilder: ErasedInstantiator<(), any Page>) {
			        self.pageBuilder = pageBuilder
			    }
			    @Instantiated(fulfilledByType: "PageProvider") public let pageBuilder: ErasedInstantiator<(), any Page>
			}
			"""#),
			Module(name: "App", dependencies: ["Library"], types: #"""
			import Library

			@Instantiable(fulfillingAdditionalTypes: [Page.self])
			public final class Cover: Instantiable, Page {
			    public init(roomBuilder: Instantiator<Room>, innerBuilder: Instantiator<Shelf>) {
			        self.roomBuilder = roomBuilder
			        self.innerBuilder = innerBuilder
			    }
			    @Instantiated public let innerBuilder: Instantiator<Shelf>
			    @Received public let roomBuilder: Instantiator<Room>
			}

			@Instantiable(generateMock: .public)
			public final class Room: Instantiable {
			    public init(shelfBuilder: Instantiator<Shelf>) {
			        self.shelfBuilder = shelfBuilder
			    }
			    @Received public let shelfBuilder: Instantiator<Shelf>
			}
			"""#),
		],
		program: { _ in #"""
		func cover(of shelf: Shelf) -> Cover { shelf.pageBuilder.instantiate() as! Cover }
		let made = cover(of: Room.mock().shelfBuilder.instantiate())
		let next = cover(of: made.innerBuilder.instantiate())
		print("made:", next !== made, cover(of: next.roomBuilder.instantiate().shelfBuilder.instantiate()) !== next)
		let shelf = Room.mock().shelfBuilder.instantiate()
		let room = Room.mock(shelfBuilder: Instantiator { shelf })
		let other = Room.mock(shelfBuilder: Instantiator { shelf }, safeDIOverrides: .init(roomBuilder: { _ in room }))
		print("passed:", room.shelfBuilder.instantiate() === shelf, other.shelfBuilder.instantiate() === shelf)
		let set = cover(of: Room.mock(safeDIOverrides: .init(roomBuilder: { _ in room })).shelfBuilder.instantiate())
		print("set:", set.roomBuilder.instantiate() === room, cover(of: set.innerBuilder.instantiate()).roomBuilder.instantiate() === room)
		let handed = cover(of: Room.mock(roomBuilder: Instantiator { room }).shelfBuilder.instantiate())
		print("handed:", handed.roomBuilder.instantiate() === room)
		"""# },
	)
}
