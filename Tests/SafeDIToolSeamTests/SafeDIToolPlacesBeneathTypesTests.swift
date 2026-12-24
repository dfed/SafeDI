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
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The builders of each library and public mock of a module, and the places beneath it, as `PlacesBeneathTypes` lists them once
/// for the module.
struct SafeDIToolPlacesBeneathTypesTests: ~Copyable {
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
	mutating func builders_listsWhatEachRootReaches_whenTwoPublicMocksAndLibraryShareTypes() async throws {
		let lists = try await lists(ofModules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			"public protocol Gauge {}",
			seamFixtureType(named: "Shared", declarations: ["@Instantiated let api: any Api", "@Instantiated let meterBuilder: SendableInstantiator<Meter>"]),
			seamFixtureType(named: "Meter", declarations: ["@Instantiated let gauge: any Gauge"]),
			publicMockFixtureType(named: "Card", declarations: ["@Instantiated let shared: Shared"]),
			publicMockFixtureType(named: "Badge", declarations: ["@Instantiated let meter: Meter", "@Instantiated let sharedBuilder: Instantiator<Shared>"]),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let shared: Shared"]),
		])])
		#expect(lists == [
			"mock Card": [
				"apiBuilder: @escaping () -> any Api",
				"gaugeSendableBuilder: @escaping @Sendable () -> any Gauge",
				"Shared.api: plain",
				"Meter.gauge: Sendable",
			],
			"mock Badge": [
				"apiBuilder: @escaping () -> any Api",
				"gaugeBuilder: @escaping () -> any Gauge",
				"gaugeSendableBuilder: @escaping @Sendable () -> any Gauge",
				"Meter.gauge: plain",
				"Shared.api: plain",
				"Meter.gauge: Sendable",
			],
			"library Home": [
				"apiBuilder: @escaping () -> any Api",
				"gaugeSendableBuilder: @escaping @Sendable () -> any Gauge",
				"Shared.api: plain",
				"Meter.gauge: Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_takesSendableBuilderForLoop_whenOneWayRoundItIsSendable() async throws {
		let lists = try await lists(ofModules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			seamFixtureType(named: "Day", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let nightBuilder: Instantiator<Night>"]),
			seamFixtureType(named: "Night", isFinalClass: true, declarations: ["@Instantiated let dayBuilder: SendableInstantiator<Day>"]),
			publicMockFixtureType(named: "Card", declarations: ["@Instantiated let day: Day"]),
			seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let night: Night"]),
		])])
		#expect(lists == [
			"mock Card": [
				"apiBuilder: @escaping () -> any Api",
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Day.api: plain",
				"Day.api: Sendable",
			],
			"library Home": [
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Day.api: Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_takesPlainBuilderToo_whenMockedTypeEntersItsOwnLoopAtTwoTypes() async throws {
		let lists = try await lists(ofModules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			publicMockFixtureType(named: "Day", declarations: ["@Instantiated let nightBuilder: SendableInstantiator<Night>", "@Instantiated let duskBuilder: SendableInstantiator<Dusk>"]),
			seamFixtureType(named: "Night", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let duskBuilder: Instantiator<Dusk>"]),
			seamFixtureType(named: "Dusk", isFinalClass: true, declarations: ["@Instantiated let dayBuilder: Instantiator<Day>"]),
			publicMockFixtureType(named: "Card", declarations: ["@Instantiated let nightBuilder: SendableInstantiator<Night>", "@Instantiated let duskBuilder: SendableInstantiator<Dusk>"]),
		])])
		#expect(lists == [
			"mock Day": [
				"apiBuilder: @escaping () -> any Api",
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Night.api: Sendable",
			],
			"mock Card": [
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Night.api: Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_spellsBuilderWithoutValue_whenOnlyTheMockedTypeInItsLoopHoldsTheForwardingPlace() async throws {
		let lists = try await lists(ofModules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			publicMockFixtureType(named: "Day", declarations: ["@Instantiated let apiBuilder: ErasedInstantiator<Int, any Api>", "@Instantiated let nightBuilder: SendableInstantiator<Night>"]),
			seamFixtureType(named: "Night", isFinalClass: true, declarations: ["@Instantiated let dayBuilder: Instantiator<Day>"]),
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let nightBuilder: SendableInstantiator<Night>"]),
		])])
		#expect(lists == [
			"mock Day": [
				"apiBuilder: @escaping ErasedInstantiator<Int, any Api>.Builder",
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Day.apiBuilder: plain",
				"Day.apiBuilder: Sendable",
			],
			"library Home": [
				"apiSendableBuilder: @escaping SendableErasedInstantiator<Int, any Api>.Builder",
				"Day.apiBuilder: Sendable",
			],
		])
	}

	@Test(arguments: ["Instantiator", "SendableInstantiator"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_takesOneFormForEveryFill_whenFillLeadsBackToTheCalledLibrary(wrapper: String) async throws {
		let lists = try await lists(ofModules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol First {}",
				"public protocol Second {}",
				"public protocol Third {}",
				seamFixtureType(named: "Top", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let first: any First", "@Instantiated let second: any Second"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveFirst", fulfilling: "First", declarations: ["@Instantiated let topBuilder: \(wrapper)<Top>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveSecond", fulfilling: "Second", declarations: ["@Instantiated let third: any Third"]),
				seamFixtureType(named: "Host", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let top: Top"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		])
		#expect(lists == [
			"library Host": wrapper == "Instantiator"
				? ["thirdBuilder: @escaping () -> any Third", "LiveSecond.third: plain"]
				: ["thirdSendableBuilder: @escaping @Sendable () -> any Third", "LiveSecond.third: Sendable"],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_takesBothBuildersForFillsPlace_whenCalledPublicMockIsBuiltAgainInside() async throws {
		// `Top`'s initializer is `internal`, so `Host`'s mock calls `Top`'s, and decides for each call whether its fill for
		// `second` is `@Sendable`. A library's call decides once for both.
		let lists = try await lists(ofModules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol First {}",
				"public protocol Second {}",
				"public protocol Third {}",
				publicMockFixtureType(named: "Top", declarations: ["@Instantiated let first: any First", "@Instantiated let second: any Second"])
					.replacingOccurrences(of: "public init(", with: "init("),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveFirst", fulfilling: "First", declarations: ["@Instantiated let topBuilder: SendableInstantiator<Top>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveSecond", fulfilling: "Second", declarations: ["@Instantiated let third: any Third"]),
				publicMockFixtureType(named: "Host", declarations: ["@Instantiated let top: Top"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		])
		#expect(lists == [
			"mock Host": [
				"thirdBuilder: @escaping () -> any Third",
				"thirdSendableBuilder: @escaping @Sendable () -> any Third",
				"LiveSecond.third: plain Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_takesBuilderForPlaceThatCallPassesOn_whenCallStandsInsideFill() async throws {
		let lists = try await lists(ofModules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol First {}",
				"public protocol Second {}",
				seamFixtureType(named: "SubA", isSeam: true, declarations: ["@Instantiated let first: any First"]),
				seamFixtureType(named: "Meter", declarations: ["@Instantiated let secondBuilder: SendableErasedInstantiator<Int, any Second>"]),
				seamFixtureType(named: "SubB", isSeam: true, declarations: ["@Instantiated let second: any Second", "@Instantiated let meter: Meter"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveFirst", fulfilling: "First", declarations: ["@Instantiated let subB: SubB"]),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let subA: SubA"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		])
		#expect(lists == [
			"library Host": [
				"secondBuilder: @escaping () -> any Second",
				"secondSendableBuilder: @escaping SendableErasedInstantiator<Int, any Second>.Builder",
				"SubB.second through SubB, member second: plain",
				"Meter.secondBuilder through SubB, member secondBuilder: Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_spellsBuilderWithoutValue_whenMockedTypeBuildsItselfInsideAndHoldsTheForwardingPlace() async throws {
		let lists = try await lists(ofModules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			publicMockFixtureType(named: "Day", declarations: ["@Instantiated let apiBuilder: ErasedInstantiator<Int, any Api>", "@Instantiated let dayBuilder: SendableInstantiator<Day>"]),
		])])
		#expect(lists == [
			"mock Day": [
				"apiBuilder: @escaping ErasedInstantiator<Int, any Api>.Builder",
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Day.apiBuilder: plain",
				"Day.apiBuilder: Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_takesSendableBuilderForOneFill_whenCallInsideAnotherFillAsksForItInside() async throws {
		let lists = try await lists(ofModules: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol First {}",
				"public protocol Second {}",
				"public protocol Third {}",
				"public protocol Fourth {}",
				seamFixtureType(named: "Sub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let second: any Second"]),
				seamFixtureType(named: "Top", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let first: any First", "@Instantiated let sub: Sub"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Mid", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveFirst", fulfilling: "First", declarations: ["@Instantiated let third: any Third", "@Instantiated let subBuilder: SendableInstantiator<Sub>"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveSecond", fulfilling: "Second", declarations: ["@Instantiated let fourth: any Fourth"]),
				seamFixtureType(named: "Host", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let top: Top"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		])
		#expect(lists == [
			"library Host": [
				"fourthSendableBuilder: @escaping @Sendable () -> any Fourth",
				"thirdBuilder: @escaping () -> any Third",
				"LiveFirst.third: plain",
				"LiveSecond.fourth: Sendable",
			],
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_answersAlike_whateverOrderTheNamesOfTheLoopsTypesSortIn() async throws {
		// The shape of the mocked type that enters its own loop at two types, with its three types named in all six orders.
		let names = ["Anchor", "Bridge", "Canal"]
		var answers = [[String: [String]]]()
		for day in names {
			for night in names where night != day {
				for dusk in names where dusk != day && dusk != night {
					let lists = try await lists(ofModules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
						"public protocol Api {}",
						publicMockFixtureType(named: day, declarations: ["@Instantiated let nightBuilder: SendableInstantiator<\(night)>", "@Instantiated let duskBuilder: SendableInstantiator<\(dusk)>"]),
						seamFixtureType(named: night, isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let duskBuilder: Instantiator<\(dusk)>"]),
						seamFixtureType(named: dusk, isFinalClass: true, declarations: ["@Instantiated let dayBuilder: Instantiator<\(day)>"]),
					])])
					answers.append(lists.reduce(into: [:]) { answers, list in
						answers[list.key.replacingOccurrences(of: day, with: "Day")] = list.value.map { $0.replacingOccurrences(of: night, with: "Night") }
					})
				}
			}
		}
		#expect(answers == [[String: [String]]](repeating: [
			"mock Day": [
				"apiBuilder: @escaping () -> any Api",
				"apiSendableBuilder: @escaping @Sendable () -> any Api",
				"Night.api: Sendable",
			],
		], count: 6))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func builders_narrowsBuilderAndNamesTheCause_whenPlaceOrCalledLibraryIsProvenPackage() async throws {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Gauge {}",
				seamFixtureType(named: "Sub", isSeam: true, declarations: ["@Instantiated let gauge: any Gauge"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
				"public protocol Meter {}",
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let meter: any Meter", "@Instantiated let sub: Sub"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let module = try await generatedRoots(ofModules: modules)
		// The tool ends in an error where a `public` library takes a builder this narrow, and writes the cause into it. The
		// sources are `public`, so that there is a tree to read, and the proof says what it would of `package` declarations.
		var publicInstantiables = module.instantiables
		publicInstantiables[.simple(name: "Sub", generics: [])] = nil
		let (places, libraries) = try Self.placesBeneathTypes(ofRoots: #require(module.rootsByForm[false]), forMockGeneration: false)
		let builders = places.builders(
			ofRoot: libraries[0].declaration,
			of: libraries[0].type,
			// A parameter only the package's tier takes, which a builder of that tier is named apart from.
			besides: [(label: "apiBuilder", access: .package)],
			scopeTypeNames: .seam,
			proof: TypeAccessProof(
				instantiables: publicInstantiables,
				plainTypeDeclarations: [("Meter", "Middle"), ("Sub", "Feature")].map { name, moduleName in
					PlainTypeDeclaration(typeDescription: .simple(name: name, generics: []), access: AccessDeclaration(level: .package), enclosingTypeAccess: [], moduleName: moduleName, packageName: "Shop")
				},
				isOwnFile: nil,
				reach: .unknown,
			),
			instantiables: module.instantiables,
		)
		#expect(builders.map { "\($0.label) \($0.narrowerTierLabels) \($0.tierAccess) \($0.accessCause == nil ? "public" : "narrowed") \($0.narrowingInnerSeam?.asSource ?? "-")" } == [
			"apiBuilder [SafeDICore.AccessLevel.package: \"apiBuilder_\"] public public -",
			"gaugeBuilder [:] package narrowed Sub",
			"meterBuilder [:] package narrowed -",
		])
	}

	@Test(arguments: PublicMockSharing.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func placesBeneathTypes_worksInProportionToTheMocks_howeverTheyShareTypes(sharing: PublicMockSharing) async throws {
		var work = [Int]()
		for mocks in sharing.mockCounts {
			try await work.append(listingWork(of: sharing.module(mocks: mocks)))
		}
		// Every size is twice the one before, so the second step up adds twice as many mocks as the first.
		#expect(work[1] > work[0])
		#expect(work[2] - work[1] <= 2 * (work[1] - work[0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func placesBeneathTypes_worksInProportionToTheLayers_whenTheLastLeadsBackToTheFirst() async throws {
		var work = [Int]()
		for layers in [4, 6, 8, 10, 12] {
			try await work.append(listingWork(of: Self.layersLeadingBack(layers)))
		}
		// Two layers more add as much work at every size.
		let workOfLayersAdded = zip(work.dropFirst(), work).map { $0 - $1 }
		#expect(workOfLayersAdded == [Int](repeating: workOfLayersAdded[0], count: 4))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A library over layers of two screens, each holding a place the app fills and a builder of one screen of the next layer or,
	/// in every second layer, of both, so that every two layers twice as many ways lead to a place, and the last layer builds the
	/// first again.
	private static func layersLeadingBack(_ layers: Int) -> ModuleFixture {
		let screens = (0..<layers).flatMap { layer in
			(0..<2).map { position in
				let next = layer + 1 < layers ? (0..<(layer % 2 + 1)).map { "\(layer + 1)x\((position + $0) % 2)" } : ["0x\(position)"]
				return seamFixtureType(
					named: "Screen\(layer)x\(position)",
					isFinalClass: true,
					declarations: ["@Instantiated let place: any Place"] + next.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
				)
			}
		}
		return ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
			"public protocol Place: AnyObject {}",
			seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen0x0Builder: Instantiator<Screen0x0>"]),
		] + screens)
	}

	/// The lines of each library's and each public mock's list in the last of `modules`, from one `PlacesBeneathTypes` for the
	/// libraries and one for the mocks: its builders, then its places.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func lists(ofModules modules: [ModuleFixture]) async throws -> [String: [String]] {
		let module = try await generatedRoots(ofModules: modules)
		return module.rootsByForm.reduce(into: [:]) { lists, form in
			lists.merge(Self.lists(ofRoots: form.value, forMockGeneration: form.key, instantiables: module.instantiables)) { $1 }
		}
	}

	/// The roots the tool generates in the last of `modules`, by whether they are mock roots, each kind sorted by type, and the
	/// declarations they reach.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedRoots(ofModules modules: [ModuleFixture]) async throws -> (rootsByForm: [Bool: [ConstructionScope]], instantiables: [TypeDescription: Instantiable]) {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await TypeFactsReportObservation.$observer.withValue(TaskLocalFunction { report in continuation.yield(report) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		// A root laid out again reports again, last with the module's settled calls.
		var rootsByForm = [Bool: [TypeDescription: ConstructionScope]]()
		var instantiables = [TypeDescription: Instantiable]()
		for await report in stream {
			let root = report.graph.graph.nodes[0].scope
			for node in report.graph.graph.nodes {
				for type in node.scope.instantiable.instantiableTypes {
					instantiables[type] = node.scope.instantiable
				}
			}
			guard root.instantiable.moduleName == modules.last?.name else { continue }
			rootsByForm[report.forMockGeneration, default: [:]][root.instantiable.concreteInstantiable] = root
		}
		return (rootsByForm.mapValues { $0.sorted { $0.key < $1.key }.map(\.value) }, instantiables)
	}

	/// The lines of the list of each library or public mock among `roots`, from one `PlacesBeneathTypes`.
	private static func lists(ofRoots roots: [ConstructionScope], forMockGeneration: Bool, instantiables: [TypeDescription: Instantiable]) -> [String: [String]] {
		let (places, listedRoots) = placesBeneathTypes(ofRoots: roots, forMockGeneration: forMockGeneration)
		return listedRoots.reduce(into: [:]) { lists, root in
			let builders = builders(ofRoot: root, in: places, forMockGeneration: forMockGeneration, instantiables: instantiables)
			lists["\(forMockGeneration ? "mock" : "library") \(root.type.concreteInstantiable.asSource)"] = builders.map { "\($0.label): \($0.readableParameterType.asSource)" }
				+ places.places(beneathRoot: root.declaration).map { beneath in
					let place = beneath.place
					let member = place.passedOn.map { " through \($0.builderKey.seamType.asSource), member \($0.member.caseName)" } ?? ""
					let forms = (beneath.takesPlainBuilder ? [" plain"] : []) + (beneath.takesSendableBuilder ? [" Sendable"] : [])
					return "\(place.ownerType.asSource).\(place.property.label)\(member):\(forms.joined())"
				}
		}
	}

	/// The places beneath the types that `roots` reach, and the libraries or public mocks among the roots.
	private static func placesBeneathTypes(ofRoots roots: [ConstructionScope], forMockGeneration: Bool) -> (places: PlacesBeneathTypes, listedRoots: [(declaration: Int, type: Instantiable)]) {
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		let declarations = TypeFactsModuleDeclarations(roots: roots, forMockGeneration: forMockGeneration, recordFacts: &recordFacts)
		let listedRoots = zip(declarations.roots, roots.map(\.instantiable)).filter { forMockGeneration ? $1.generateMock == .public : $1.generatesDependencyTree }
		return (PlacesBeneathTypes(in: declarations), listedRoots.map { (declaration: $0, type: $1) })
	}

	private static func builders(
		ofRoot root: (declaration: Int, type: Instantiable),
		in places: PlacesBeneathTypes,
		forMockGeneration: Bool,
		instantiables: [TypeDescription: Instantiable],
	) -> [PlacesBeneathTypes.Builder] {
		places.builders(
			ofRoot: root.declaration,
			of: root.type,
			besides: [],
			scopeTypeNames: forMockGeneration ? .publicMock : .seam,
			proof: TypeAccessProof(instantiables: instantiables, plainTypeDeclarations: [], isOwnFile: nil, reach: .unknown),
			instantiables: instantiables,
		)
	}

	/// The work of listing the builders of every library and public mock of `module`, and the places beneath its libraries, which
	/// alone write them.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func listingWork(of module: ModuleFixture) async throws -> Int {
		let (rootsByForm, instantiables) = try await generatedRoots(ofModules: [module])
		let work = GenerationWorkTotals()
		GenerationWork.$observer.withValue(work.observer) {
			for (forMockGeneration, roots) in rootsByForm {
				let (places, listedRoots) = Self.placesBeneathTypes(ofRoots: roots, forMockGeneration: forMockGeneration)
				for root in listedRoots {
					_ = Self.builders(ofRoot: root, in: places, forMockGeneration: forMockGeneration, instantiables: instantiables)
					if !forMockGeneration {
						_ = places.places(beneathRoot: root.declaration)
					}
				}
			}
		}
		return work.recorded.reduce(0) { $1.step == .listingPlacesBeneathTypes ? $0 + $1.elementCount : $0 }
	}
}

/// How the public mocks of a module share the types beneath them.
enum PublicMockSharing: CaseIterable, CustomTestStringConvertible {
	/// Every mock builds the same four types, each with a place.
	case sharingTypes
	/// Every mock builds a type of its own, with a place.
	case sharingNothing
	/// Every mock builds the next, and the last holds the place.
	case inChain
	/// Every mock builds the next through a `SendableInstantiator`, the last builds the first, and each holds a place.
	case inLoop

	var testDescription: String {
		switch self {
		case .sharingTypes:
			"mocks that share four types"
		case .sharingNothing:
			"mocks that share nothing"
		case .inChain:
			"mocks in a chain"
		case .inLoop:
			"mocks in a loop"
		}
	}

	/// Three sizes, each twice the one before.
	var mockCounts: [Int] {
		switch self {
		case .sharingTypes, .sharingNothing:
			[50, 100, 200]
		case .inChain:
			[10, 20, 40]
		case .inLoop:
			[5, 10, 20]
		}
	}

	func module(mocks: Int) -> ModuleFixture {
		let place = "@Instantiated let place: any Place"
		let types = switch self {
		case .sharingTypes:
			(0..<4).map { seamFixtureType(named: "Shared\($0)", declarations: [place]) }
				+ (0..<mocks).map { publicMockFixtureType(named: "Card\($0)", declarations: (0..<4).map { "@Instantiated let shared\($0): Shared\($0)" }) }
		case .sharingNothing:
			(0..<mocks).flatMap { [
				seamFixtureType(named: "Own\($0)", declarations: [place]),
				publicMockFixtureType(named: "Card\($0)", declarations: ["@Instantiated let own\($0): Own\($0)"]),
			] }
		case .inChain:
			(0..<mocks).map { publicMockFixtureType(named: "Card\($0)", declarations: [$0 + 1 == mocks ? place : "@Instantiated let card\($0 + 1): Card\($0 + 1)"]) }
		case .inLoop:
			(0..<mocks).map { publicMockFixtureType(named: "Card\($0)", declarations: [place, "@Instantiated let card\(($0 + 1) % mocks)Builder: SendableInstantiator<Card\(($0 + 1) % mocks)>"]) }
		}
		return ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Place {}"] + types)
	}
}

/// The source of a public mocked type.
private func publicMockFixtureType(named name: String, declarations: [String]) -> String {
	seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
		.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
}
