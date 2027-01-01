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

/// `Car` leaves the place of its `drive`, which the library type `Motor` fills, and `Motor` that of its `engine`, which the
/// library type `Piston` fills, and of its `starter`, which `Crank` fills. The places of these two are built only if
/// available. `Garage`, which builds a `Car`, asks for them,
/// and keeps the initializer that SafeDI 2.4.6 gave it, which didn’t, for code people wrote.
struct SafeDIToolLibraryKeptInitializerTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesNilOrWhatCallerBuilds_whenHandWrittenCodeCallsEitherInitializer(reversed: Bool) async throws {
		// The place of the radio and the user are what the initializer took in SafeDI 2.4.6.
		try await expect(
			"""
			{
				let user = User()
				let kept = Garage(user: user, radioBuilder: { Tuner(user: user) })
				let given = Garage(user: user, oilOptionalBuilder: { ThinOil() }, radioBuilder: { Tuner(user: user) }, sparkOptionalBuilder: { Plug() })
				return [kept, given].flatMap { garage in
					let motor = garage.carBuilder.instantiate().drive as! Motor
					return [garage.radio, garage.user, (motor.engine as! Piston).oil as Any, (motor.starter as! Crank).spark as Any]
				}
			}()
			""",
			toEqual: """
			{
				let user = User()
				return [Tuner(user: user), user, Oil?.none as Any, Spark?.none as Any, Tuner(user: user), user, ThinOil() as Oil? as Any, Plug() as Spark? as Any]
			}()
			""",
			in: Self.garageText(configuresPlainInitializers: true, garageTakesArguments: true),
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesAppsValuesToGeneratedCallAndNilToHandWrittenOne_whenKeptInitializerTakesNoArgument(configuresPlainInitializers: Bool, reversed: Bool) async throws {
		// `Street`, which builds a `Garage`, keeps its own in turn.
		try await expect(
			"""
			[Garage(), Street().garage, Root().street.garage].flatMap { garage in
				let motor = garage.carBuilder.instantiate().drive as! Motor
				return [(motor.engine as! Piston).oil as Any, (motor.starter as! Crank).spark as Any]
			}
			""",
			toEqual: "[Oil?.none as Any, Spark?.none as Any, Oil?.none as Any, Spark?.none as Any, ThinOil() as Oil? as Any, Plug() as Spark? as Any]",
			in: Self.garageText(configuresPlainInitializers: configuresPlainInitializers),
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksForOtherPlaces_whenPublicInitializerCannotTakeBuilderForOne(configuresPlainInitializers: Bool, reversed: Bool) async throws {
		// `Spark` is `package`, so no `public` initializer takes a builder for it, and the app’s `Plug` can’t be given.
		try await expect(
			"""
			[Garage(), Street().garage, Root().street.garage].flatMap { garage in
				let motor = garage.carBuilder.instantiate().drive as! Motor
				return [(motor.engine as! Piston).oil as Any, (motor.starter as! Crank).spark as Any]
			}
			""",
			toEqual: "[Oil?.none as Any, Spark?.none as Any, Oil?.none as Any, Spark?.none as Any, ThinOil() as Oil? as Any, Spark?.none as Any]",
			in: Self.garageText(configuresPlainInitializers: configuresPlainInitializers, sparkAccess: "package"),
			hasLibraryTypeForRoot: true,
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksForOtherPlaces_whenPlaceThatNoBuilderCanTakeIsOfTypeWithoutOwnTree(reversed: Bool) async throws {
		// `Crank` is no library type here, so `Garage`’s own tree holds the place of its `spark`.
		try await expect(
			"""
			[Garage(), Street().garage, Root().street.garage].flatMap { garage in
				let motor = garage.carBuilder.instantiate().drive as! Motor
				return [(motor.engine as! Piston).oil as Any, (motor.starter as! Crank).spark as Any]
			}
			""",
			toEqual: "[Oil?.none as Any, Spark?.none as Any, Oil?.none as Any, Spark?.none as Any, ThinOil() as Oil? as Any, Spark?.none as Any]",
			in: Self.garageText(configuresPlainInitializers: false, sparkAccess: "package", crankHasOwnTree: false),
			hasLibraryTypeForRoot: true,
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsBuildersLabel_whenNewlyAskedPlaceHasTypeOfSameName(reversed: Bool) async throws {
		// `Cars.Radio` and `Cars_Radio` give one name, so a builder of one is named apart from a builder of the other. SafeDI 2.4.6
		// named `Garage`’s builder apart from the place it left `nil`, and `Street`’s from none, since it saw no such place there.
		try await expect(
			"""
			{
				let kept = Garage(cars_RadioOptional_Cars_Radio_OptionalBuilder: { Tuner() })
				let given = Garage(cars_RadioOptional_Cars_Radio_OptionalBuilder: { Tuner() }, cars_RadioOptional_Cars_Radio_Optional_Builder: { PocketRadio() })
				let street = Street(cars_RadioOptionalBuilder: { Tuner() })
				return [kept, given].map { $0.radio as Any } + [street.radio as Any] + [kept.carBuilder, given.carBuilder, street.garage.carBuilder].map { (($0.instantiate().drive as! Motor).engine as! Piston).radio as Any }
			}()
			""",
			toEqual: "[Tuner() as Radio? as Any, Tuner() as Radio? as Any, Tuner() as Radio? as Any, Cars_Radio?.none as Any, PocketRadio() as Cars_Radio? as Any, Cars_Radio?.none as Any]",
			in: Self.radioText,
			reversed: reversed,
		)
	}

	@Test(arguments: HouseInitializer.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryPlaceWhatCallerBuilds_whenKeptInitializerTakesOnlySendableBuilder(initializer: HouseInitializer, reversed: Bool) async throws {
		// `House` also asks for a plain builder of the window of `Bolt`, which SafeDI 2.4.6 didn’t, so a call without one has to give
		// `Bolt` a window on every way into the loop: through `gate`, `hall` and `passage`, and on each way round.
		let windows = """
			func windows(of bolt: Bolt, opens: Int) -> [Any] {
				[bolt.window as Any] + (opens == 0 ? [] : windows(of: (bolt.porch.instantiate().post as! Pole).gate.instantiate().latch as! Bolt, opens: opens - 1) + windows(of: bolt.passage.instantiate().gate.instantiate().latch as! Bolt, opens: opens - 1))
			}
			return [house.gate, house.passage.gate].map { $0.instantiate().latch as! Bolt }.flatMap { windows(of: $0, opens: 2) } + windows(of: house.hall.instantiate().gate.instantiate().latch as! Bolt, opens: 2)
		}()
		"""
		try await expect(
			"{\n\tlet house = \(initializer.call)\n\(windows)",
			toEqual: "{\n\tlet house = Root().house\n\(windows)",
			in: Self.houseText(of: initializer),
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryPlaceWhatCallerBuilds_whenCallerGivesOnlySendableBuilderOfPlaceThatPlainCodeReadsToo(windowIsRequired: Bool, reversed: Bool) async throws {
		// A `@Sendable` function of `Passage` leads back to it, so SafeDI 2.4.6 made every function that builds a `Passage`
		// `@Sendable` and asked for no plain builder. `Cottage` now asks for both.
		let windows = """
			func windows(of passage: Passage, opens: Int) -> [Any] {
				[passage.window as Any] + (opens == 0 ? [] : windows(of: passage.passage.instantiate(), opens: opens - 1) + windows(of: passage.room.instantiate().passage, opens: opens - 1))
			}
			let pole = cottage.porch.instantiate().post as! Pole
			let laterPole = pole.hall.instantiate().porch.instantiate().post as! Pole
			return [pole, laterPole].flatMap { windows(of: $0.passage.instantiate(), opens: 3) }
		}()
		"""
		try await expect(
			"{\n\tlet cottage = Cottage(\(windowIsRequired ? "windowSendableBuilder" : "windowOptionalSendableBuilder"): { Glass() })\n\(windows)",
			toEqual: "{\n\tlet cottage = Root().cottage\n\(windows)",
			in: Self.cottageText(windowIsRequired: windowIsRequired),
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesCallToHandWrittenInitializer_whenItTakesOnlySendableBuilder(reversed: Bool) async throws {
		// `Garage` asks for two builders, and one can’t stand for the other. Nothing is reported, and the call builds what the
		// person who wrote the initializer gives: neither oil of the caller’s.
		let text = Self.garageText(plainOneForwards: true).replacingOccurrences(of: "public protocol Oil: AnyObject {}", with: """
		public protocol Oil: AnyObject {}
		public final class DryOil: Oil {}
		""") + """

		// module: App package: Shop
		import Cars
		import Garages
		import Motors
		@Instantiable(fulfillingAdditionalTypes: [Oil.self])
		public final class ThickOil: Instantiable, Oil {
			public init() {}
		}
		@Instantiable
		public final class ThinOil: Instantiable, Oil {
			public init(grade: Int) { self.grade = grade }
			@Forwarded public let grade: Int
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(garage: Garage) { self.garage = garage }
			@Instantiated public let garage: Garage
		}
		"""
		try await expect(
			"""
			{
				let garage = Garage(oilSendableBuilder: { ThickOil() })
				return [garage.canBuilder.instantiate().oil, ((garage.carBuilder.instantiate().drive as! Motor).engine as! Piston).oil.instantiate(1)]
			}()
			""",
			toEqual: "[DryOil() as any Oil, DryOil() as any Oil]",
			in: text.replacingOccurrences(of: "public final class Garage: Instantiable {", with: """
			public final class Garage: Instantiable {
				public convenience init(oilSendableBuilder: @escaping @Sendable () -> any Oil) { self.init(oilSendableBuilder: { DryOil() }, thinOil_OilBuilder: { _ in DryOil() }) }
			"""),
			oneModuleOf: text,
			reversed: reversed,
		)
	}

	/// The types that the plain and the `@Sendable` builder of an oil forward, each spelled by another library type.
	enum ForwardedGrades: CaseIterable {
		case sameSpelling
		case withAndWithoutModule
		case withAndWithoutAny

		var pistonsAndCans: (String, String) {
			switch self {
			case .sameSpelling: ("Int", "Int")
			case .withAndWithoutModule: ("Int", "Swift.Int")
			case .withAndWithoutAny: ("any Grade", "Grade")
			}
		}
	}

	@Test(arguments: ForwardedGrades.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryPlaceWhatSendableBuilderBuilds_whenBothBuildersForwardOneTypeInTwoSpellings(grades: ForwardedGrades, reversed: Bool) async throws {
		// The initializer that takes only the `@Sendable` builder gives it to `Piston`’s place too, which takes the same value.
		let (pistonForwards, canForwards) = grades.pistonsAndCans
		let text = Self.garageText(pistonForwards: pistonForwards, canForwards: canForwards).replacingOccurrences(of: "public protocol Oil: AnyObject {}", with: """
		public protocol Oil: AnyObject {}
		public protocol Grade: Sendable {}
		extension Int: Grade {}
		""") + """

		// module: App package: Shop
		import Cars
		import Garages
		import Motors
		@Instantiable(fulfillingAdditionalTypes: [Oil.self])
		public final class ThinOil: Instantiable, Oil {
			public init(grade: \(pistonForwards)) { self.grade = grade }
			@Forwarded public let grade: \(pistonForwards)
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(garage: Garage) { self.garage = garage }
			@Instantiated public let garage: Garage
		}
		"""
		try await expect(
			"""
			{
				let garage = Garage(thinOil_OilSendableBuilder: { ThinOil(grade: $0) })
				return [garage.canBuilder.instantiate().oil.instantiate(1), ((garage.carBuilder.instantiate().drive as! Motor).engine as! Piston).oil.instantiate(2)]
			}()
			""",
			toEqual: "[ThinOil(grade: 1) as any Oil, ThinOil(grade: 2) as any Oil]",
			in: text,
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryPlaceWhatSendableBuilderBuilds_whenBothBuildersOfALoopForwardAValue(reversed: Bool) async throws {
		// SafeDI 2.4.6 gave `Cottage` only the initializer that takes the `@Sendable` builder.
		try await expect(
			"""
			{
				let cottage = Cottage(glass_WindowSendableBuilder: { Glass(grade: $0) })
				return [cottage.passage.window.instantiate(1), cottage.room.instantiate().passage.window.instantiate(2)]
			}()
			""",
			toEqual: "[Glass(grade: 1) as any Window, Glass(grade: 2) as any Window]",
			in: Self.cottageOfPassageAndRoomText(window: "@Instantiated(fulfilledByType: \"Glass\") public let window: ErasedInstantiator<Int, any Window>", glassIsForwardedGrade: true),
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesInitializerOfSendableBuilderAlone_whenItLeadsToEveryPlaceOfThePlainOne(opensShed: Bool) async throws {
		// `Shed` stands outside the loop, so the `@Sendable` builder doesn’t lead to its window, and nor did it on SafeDI 2.4.6.
		let text = Self.cottageOfPassageAndRoomText(window: "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", glassIsForwardedGrade: false, opensShed: opensShed)
		let app = LibraryOwnTreeApp(name: "sendable-builder-alone", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		let initializers = output.modules["Home"]?.generatedFiles["Home.swift"].map(Self.initializers)
		let initializerOfBothBuilders = """
		/// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		public convenience init(windowOptionalBuilder: @escaping () -> (any Window)?, windowOptionalSendableBuilder: @escaping @Sendable () -> (any Window)?) {
		"""
		let initializerOfLevels = """
		/// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		/// From code you write, call the initializer above instead.
		public convenience init(__safeDI_windowOptionalBuilder: SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?>, __safeDI_windowOptionalSendableBuilder: SafeDISendableScope_WindowOptional.__safeDI_Builder<(any Window)?>) {
		"""
		let initializerOfSendableBuilder = """
		/// For code you write that gives no `windowOptionalBuilder`: `windowOptionalSendableBuilder` also builds what `windowOptionalBuilder` would.
		/// To give it, call the initializer that takes it.
		public convenience init(windowOptionalSendableBuilder: @escaping @Sendable () -> (any Window)?) {
		"""
		#expect(initializers == [initializerOfBothBuilders, initializerOfLevels] + (opensShed ? [] : [initializerOfSendableBuilder]))
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesCallToHandWrittenInitializer_whenItTakesSendableBuilderThatStandsForPlainOneToo(reversed: Bool) async throws {
		// SafeDI would write an initializer with the same argument beside it, which Swift refuses. The call builds what the person
		// who wrote the initializer gives: no window of the caller’s.
		let text = Self.cottageOfPassageAndRoomText(window: "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", glassIsForwardedGrade: false)
		try await expect(
			"""
			{
				let cottage = Cottage(windowOptionalSendableBuilder: { Glass() })
				return [cottage.passage.window as Any, cottage.room.instantiate().passage.window as Any]
			}()
			""",
			toEqual: "[Optional(Shutter() as any Window) as Any, Optional(Shutter() as any Window) as Any]",
			in: text.replacingOccurrences(of: "public final class Cottage: Instantiable, @unchecked Sendable {", with: """
			public final class Cottage: Instantiable, @unchecked Sendable {
				public convenience init(windowOptionalSendableBuilder: @escaping @Sendable () -> (any Window)?) { self.init(windowOptionalBuilder: { Shutter() }, windowOptionalSendableBuilder: { Shutter() }) }
			"""),
			oneModuleOf: text,
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeSwiftBuilds_whenPlainAndSendableBuilderOfOneTypeForwardDifferentValues(plainOneForwards: Bool, reversed: Bool) async throws {
		// `Piston`’s place takes the plain builder and `Can`’s the `@Sendable` one. Neither can stand for the other, so an
		// initializer without the plain one could give `Piston` nothing.
		let app = LibraryOwnTreeApp(name: "builders-forward-different-values", text: Self.garageText(plainOneForwards: plainOneForwards), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesNilOnlyWhereNoSendableBuilderIsGiven_whenKeptInitializerLeavesTwoBuildersOut(reversed: Bool) async throws {
		// `Can` reads its oil in a `@Sendable` function, so SafeDI 2.4.6 asked for a `@Sendable` builder of it.
		try await expect(
			"""
			{
				let garage = Garage(oilOptionalSendableBuilder: { ThinOil() })
				let motor = garage.carBuilder.instantiate().drive as! Motor
				return [garage.canBuilder.instantiate().oil as Any, (motor.engine as! Piston).oil as Any, (motor.starter as! Crank).spark as Any]
			}()
			""",
			toEqual: "[ThinOil() as Oil? as Any, ThinOil() as Oil? as Any, Spark?.none as Any]",
			in: Self.garageText(configuresPlainInitializers: true, garageHoldsCans: true),
			reversed: reversed,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesWhatKeptInitializerGivesForBuildersItLeavesOut_whenOneHasSendableBuilder() async throws {
		let app = LibraryOwnTreeApp(name: "kept-initializer", text: Self.garageText(configuresPlainInitializers: true, garageHoldsCans: true), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Garages"]?.generatedFiles["Garages.swift"] == generatedFileHeader + """
		#if canImport(Cars)
		import Cars
		#endif
		#if canImport(Motors)
		import Motors
		#endif

		extension Crank {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_SparkOptionalCarrier<__safeDI_Built> {
		        public let spark: () -> __safeDI_Built

		        public init(spark: @escaping () -> __safeDI_Built) {
		            self.spark = spark
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(sparkOptionalBuilder: @escaping () -> (any Spark)?) {
		        @Sendable nonisolated func __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built> {
		            .init(spark: { __safeDI_builder() })
		        }
		        self.init(__safeDI_sparkOptionalBuilder: __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional(sparkOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_sparkOptionalBuilder: __safeDI_SparkOptionalCarrier<(any Spark)?>) {
		        let spark: (any Spark)? = __safeDI_sparkOptionalBuilder.spark()
		        self.init(spark: spark)
		    }
		}

		public typealias __safeDI_Garages_Crank = Crank

		extension Crank {
		    public enum __safeDI_Crank_EC6EFDA9D51CFD66 {}
		}

		extension Garage {
		    nonisolated public enum SafeDIScope_OilOptional {
		        nonisolated public struct carBuilder_driveBuilder_Values {}

		        nonisolated public enum Motor_Scope {
		            nonisolated public struct drive_engineBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drive_engineBuilder: (drive_engineBuilder_Values) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built>>

		                public init(drive_engineBuilder: @escaping (drive_engineBuilder_Values) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built>>) {
		                    self.drive_engineBuilder = drive_engineBuilder
		                }
		            }
		        }

		        nonisolated public enum Can_Scope {
		            nonisolated public struct oil_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let oil: (oil_Values) -> __safeDI_Built

		                public init(oil: @escaping (oil_Values) -> __safeDI_Built) {
		                    self.oil = oil
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let carBuilder_driveBuilder: (carBuilder_driveBuilder_Values) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(carBuilder_driveBuilder: @escaping (carBuilder_driveBuilder_Values) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.carBuilder_driveBuilder = carBuilder_driveBuilder
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_OilOptional {
		        nonisolated public struct canBuilder_Values: Sendable {}

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let canBuilder: @Sendable (canBuilder_Values) -> SafeDIScope_OilOptional.Can_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(canBuilder: @escaping @Sendable (canBuilder_Values) -> SafeDIScope_OilOptional.Can_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.canBuilder = canBuilder
		            }
		        }
		    }

		    nonisolated public enum SafeDIScope_SparkOptional {
		        nonisolated public struct carBuilder_driveBuilder_Values {}

		        nonisolated public enum Motor_Scope {
		            nonisolated public struct drive_starterBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drive_starterBuilder: (drive_starterBuilder_Values) -> __safeDI_Motors_Motor.__safeDI_StarterCarrier<__safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built>>

		                public init(drive_starterBuilder: @escaping (drive_starterBuilder_Values) -> __safeDI_Motors_Motor.__safeDI_StarterCarrier<__safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built>>) {
		                    self.drive_starterBuilder = drive_starterBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let carBuilder_driveBuilder: (carBuilder_driveBuilder_Values) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(carBuilder_driveBuilder: @escaping (carBuilder_driveBuilder_Values) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.carBuilder_driveBuilder = carBuilder_driveBuilder
		            }
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(oilOptionalBuilder: @escaping () -> (any Oil)?, oilOptionalSendableBuilder: @escaping @Sendable () -> (any Oil)?, sparkOptionalBuilder: @escaping () -> (any Spark)?) {
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_OilOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(carBuilder_driveBuilder: { _ in __safeDI_noScope_Car_SafeDICarrierScope_Drive({ __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Car_SafeDICarrierScope_Drive<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<__safeDI_Built> {
		            .init(drive: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(drive_engineBuilder: { _ in __safeDI_noScope_Motor_SafeDICarrierScope_Engine({ __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Motor_SafeDICarrierScope_Engine<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Built> {
		            .init(engine: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built> {
		            .init(oil: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDISendableScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDISendableScope_OilOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(canBuilder: { _ in __safeDI_noScope_Garage_SafeDIScope_OilOptional_Can_Scope(__safeDI_builder) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional_Can_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_OilOptional.Can_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(oil: { _ in __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_SparkOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(carBuilder_driveBuilder: { _ in __safeDI_noScope_Car_SafeDICarrierScope_Drive({ __safeDI_noScope_Garage_SafeDIScope_SparkOptional_Motor_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_SparkOptional_Motor_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(drive_starterBuilder: { _ in __safeDI_noScope_Motor_SafeDICarrierScope_Starter({ __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Motor_SafeDICarrierScope_Starter<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Motors_Motor.__safeDI_StarterCarrier<__safeDI_Built> {
		            .init(starter: { _ in __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built> {
		            .init(spark: { __safeDI_builder() })
		        }
		        self.init(__safeDI_oilOptionalBuilder: __safeDI_noScope_Garage_SafeDIScope_OilOptional(oilOptionalBuilder), __safeDI_oilOptionalSendableBuilder: __safeDI_noScope_Garage_SafeDISendableScope_OilOptional(oilOptionalSendableBuilder), __safeDI_sparkOptionalBuilder: __safeDI_noScope_Garage_SafeDIScope_SparkOptional(sparkOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_oilOptionalBuilder: SafeDIScope_OilOptional.__safeDI_Builder<(any Oil)?>, __safeDI_oilOptionalSendableBuilder: SafeDISendableScope_OilOptional.__safeDI_Builder<(any Oil)?>, __safeDI_sparkOptionalBuilder: SafeDIScope_SparkOptional.__safeDI_Builder<(any Spark)?>) {
		        @inline(never) func __safeDI_driveBuilder(up: __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>, up_above: __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<(any Spark)?>>) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<any Drive> {
		            .init(drive: { __safeDI_drive(up: up.drive().drive_engineBuilder(SafeDIScope_OilOptional.Motor_Scope.drive_engineBuilder_Values()), up_above: up_above.drive().drive_starterBuilder(SafeDIScope_SparkOptional.Motor_Scope.drive_starterBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_drive(up: __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<(any Oil)?>>, up_above: __safeDI_Motors_Motor.__safeDI_StarterCarrier<__safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<(any Spark)?>>) -> Motor {
		            _ = Motor.__safeDI_Motor_B6DF28B82C0BC58C.self // If this line does not compile, compile the code SafeDI generates for module Motors into Motors: under Bazel, add Motors’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Motor(__safeDI_engineBuilder: __safeDI_engineBuilder(up: up), __safeDI_starterBuilder: __safeDI_starterBuilder(up: up_above))
		        }
		        @inline(never) func __safeDI_engineBuilder(up: __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<(any Oil)?>>) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<any Engine> {
		            .init(engine: { __safeDI_engine(up: up.engine()) })
		        }
		        @inline(never) func __safeDI_engine(up: __safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<(any Oil)?>) -> Piston {
		            _ = Piston.__safeDI_Piston_0CFC4946F581AF7A.self
		            return Piston(__safeDI_oilOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_starterBuilder(up: __safeDI_Motors_Motor.__safeDI_StarterCarrier<__safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<(any Spark)?>>) -> __safeDI_Motors_Motor.__safeDI_StarterCarrier<any Starter> {
		            .init(starter: { values_engine in __safeDI_starter(up: up.starter(values_engine)) })
		        }
		        @inline(never) func __safeDI_starter(up: __safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<(any Spark)?>) -> Crank {
		            _ = Crank.__safeDI_Crank_EC6EFDA9D51CFD66.self
		            return Crank(__safeDI_sparkOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_carBuilder(up: __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>, up_above: __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_SparkOptional.Motor_Scope.__safeDI_Builder<(any Spark)?>>) -> Car {
		            _ = Car.__safeDI_Car_F4A6D0BBB9A45049.self // If this line does not compile, compile the code SafeDI generates for module Cars into Cars: under Bazel, add Cars’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Car(__safeDI_driveBuilder: __safeDI_driveBuilder(up: up, up_above: up_above))
		        }
		        let carBuilder = Instantiator<Car> {
		            __safeDI_carBuilder(up: __safeDI_oilOptionalBuilder.carBuilder_driveBuilder(SafeDIScope_OilOptional.carBuilder_driveBuilder_Values()), up_above: __safeDI_sparkOptionalBuilder.carBuilder_driveBuilder(SafeDIScope_SparkOptional.carBuilder_driveBuilder_Values()))
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_canBuilder(up: SafeDIScope_OilOptional.Can_Scope.__safeDI_Builder<(any Oil)?>) -> Can {
		            let oil: (any Oil)? = up.oil(SafeDIScope_OilOptional.Can_Scope.oil_Values())
		            return Can(oil: oil)
		        }
		        let canBuilder = SendableInstantiator<Can> {
		            __safeDI_canBuilder(up: __safeDI_oilOptionalSendableBuilder.canBuilder(SafeDISendableScope_OilOptional.canBuilder_Values()))
		        }
		        self.init(carBuilder: carBuilder, canBuilder: canBuilder)
		    }

		    /// For code you write that gives no `oilOptionalBuilder` or `sparkOptionalBuilder`: every place that `sparkOptionalBuilder` builds is `nil`, and `oilOptionalSendableBuilder` also builds what `oilOptionalBuilder` would.
		    /// To give them, call the initializer that takes them.
		    public convenience init(oilOptionalSendableBuilder: @escaping @Sendable () -> (any Oil)?) {
		        self.init(oilOptionalBuilder: oilOptionalSendableBuilder, oilOptionalSendableBuilder: oilOptionalSendableBuilder, sparkOptionalBuilder: { nil })
		    }
		}

		public typealias __safeDI_Garages_Garage = Garage

		extension Garage {
		    public enum __safeDI_Garage_1C99BA5F42E1C32E {}
		}

		extension Piston {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_OilOptionalCarrier<__safeDI_Built> {
		        public let oil: () -> __safeDI_Built

		        public init(oil: @escaping () -> __safeDI_Built) {
		            self.oil = oil
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(oilOptionalBuilder: @escaping () -> (any Oil)?) {
		        @Sendable nonisolated func __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built> {
		            .init(oil: { __safeDI_builder() })
		        }
		        self.init(__safeDI_oilOptionalBuilder: __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional(oilOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_oilOptionalBuilder: __safeDI_OilOptionalCarrier<(any Oil)?>) {
		        let oil: (any Oil)? = __safeDI_oilOptionalBuilder.oil()
		        self.init(oil: oil)
		    }
		}

		public typealias __safeDI_Garages_Piston = Piston

		extension Piston {
		    public enum __safeDI_Piston_0CFC4946F581AF7A {}
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesPlaceLeftNilAndItsCauseOnInitializers_whenPublicInitializerCannotTakeBuilderForIt() async throws {
		let app = LibraryOwnTreeApp(name: "kept-initializer", text: Self.garageText(configuresPlainInitializers: true, sparkAccess: "package"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).withLibraryTypesForRoots
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Garages"]?.generatedFiles["Garages.swift"] == generatedFileHeader + """
		#if canImport(Cars)
		import Cars
		#endif
		#if canImport(Motors)
		import Motors
		#endif

		extension Crank {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_SparkOptionalCarrier<__safeDI_Built> {
		        public let spark: () -> __safeDI_Built

		        public init(spark: @escaping () -> __safeDI_Built) {
		            self.spark = spark
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    package convenience init(sparkOptionalBuilder: @escaping () -> (any Spark)?) {
		        @Sendable nonisolated func __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built> {
		            .init(spark: { __safeDI_builder() })
		        }
		        self.init(__safeDI_sparkOptionalBuilder: __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional(sparkOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    package convenience init(__safeDI_sparkOptionalBuilder: __safeDI_SparkOptionalCarrier<(any Spark)?>) {
		        let spark: (any Spark)? = __safeDI_sparkOptionalBuilder.spark()
		        self.init(spark: spark)
		    }
		}

		package typealias __safeDI_Garages_Crank = Crank

		extension Crank {
		    public enum __safeDI_Crank_AAEF55CEB2AD31F9 {}
		}

		extension Garage {
		    nonisolated public enum SafeDIScope_OilOptional {
		        nonisolated public struct carBuilder_driveBuilder_Values {}

		        nonisolated public enum Motor_Scope {
		            nonisolated public struct drive_engineBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drive_engineBuilder: (drive_engineBuilder_Values) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built>>

		                public init(drive_engineBuilder: @escaping (drive_engineBuilder_Values) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built>>) {
		                    self.drive_engineBuilder = drive_engineBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let carBuilder_driveBuilder: (carBuilder_driveBuilder_Values) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(carBuilder_driveBuilder: @escaping (carBuilder_driveBuilder_Values) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.carBuilder_driveBuilder = carBuilder_driveBuilder
		            }
		        }
		    }

		    /// `spark` of `Crank` is `nil`: a `public` initializer can’t take a builder for it. `Crank`’s own `@Instantiable` declaration is `package`.
		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(oilOptionalBuilder: @escaping () -> (any Oil)?) {
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_OilOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(carBuilder_driveBuilder: { _ in __safeDI_noScope_Car_SafeDICarrierScope_Drive({ __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Car_SafeDICarrierScope_Drive<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<__safeDI_Built> {
		            .init(drive: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Garage.SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(drive_engineBuilder: { _ in __safeDI_noScope_Motor_SafeDICarrierScope_Engine({ __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Motor_SafeDICarrierScope_Engine<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Built> {
		            .init(engine: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built> {
		            .init(oil: { __safeDI_builder() })
		        }
		        self.init(__safeDI_oilOptionalBuilder: __safeDI_noScope_Garage_SafeDIScope_OilOptional(oilOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_oilOptionalBuilder: SafeDIScope_OilOptional.__safeDI_Builder<(any Oil)?>) {
		        @inline(never) func __safeDI_driveBuilder(up: __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>) -> __safeDI_Cars_Car.__safeDI_DriveCarrier<any Drive> {
		            .init(drive: { __safeDI_drive(up: up.drive().drive_engineBuilder(SafeDIScope_OilOptional.Motor_Scope.drive_engineBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_drive(up: __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<(any Oil)?>>) -> Motor {
		            _ = Motor.__safeDI_Motor_B6DF28B82C0BC58C.self // If this line does not compile, compile the code SafeDI generates for module Motors into Motors: under Bazel, add Motors’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Motor(__safeDI_engineBuilder: __safeDI_engineBuilder(up: up), __safeDI_starterBuilder: __safeDI_starterBuilder())
		        }
		        @inline(never) func __safeDI_engineBuilder(up: __safeDI_Motors_Motor.__safeDI_EngineCarrier<__safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<(any Oil)?>>) -> __safeDI_Motors_Motor.__safeDI_EngineCarrier<any Engine> {
		            .init(engine: { __safeDI_engine(up: up.engine()) })
		        }
		        @inline(never) func __safeDI_engine(up: __safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<(any Oil)?>) -> Piston {
		            _ = Piston.__safeDI_Piston_0CFC4946F581AF7A.self
		            return Piston(__safeDI_oilOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_starterBuilder() -> __safeDI_Motors_Motor.__safeDI_StarterCarrier<any Starter> {
		            .init(starter: { values_engine in __safeDI_starter() })
		        }
		        @inline(never) func __safeDI_starter() -> Crank {
		            _ = Crank.__safeDI_Crank_AAEF55CEB2AD31F9.self
		            return Crank(__safeDI_sparkOptionalBuilder: {
		                    @Sendable nonisolated func __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built> {
		                        .init(spark: { __safeDI_builder() })
		                    }
		                    return __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional({ nil })
		                }())
		        }
		        @inline(never) func __safeDI_carBuilder(up: __safeDI_Cars_Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>) -> Car {
		            _ = Car.__safeDI_Car_F4A6D0BBB9A45049.self // If this line does not compile, compile the code SafeDI generates for module Cars into Cars: under Bazel, add Cars’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Car(__safeDI_driveBuilder: __safeDI_driveBuilder(up: up))
		        }
		        let carBuilder = Instantiator<Car> {
		            __safeDI_carBuilder(up: __safeDI_oilOptionalBuilder.carBuilder_driveBuilder(SafeDIScope_OilOptional.carBuilder_driveBuilder_Values()))
		        }
		        self.init(carBuilder: carBuilder)
		    }

		    /// For code you write that gives no `oilOptionalBuilder`: every place that it builds is `nil`.
		    /// To give it, call the initializer that takes it.
		    public convenience init() {
		        self.init(oilOptionalBuilder: { nil })
		    }
		}

		public typealias __safeDI_Garages_Garage = Garage

		extension Garage {
		    public enum __safeDI_Garage_8EEEF16F26D6875A {}
		}

		extension Piston {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_OilOptionalCarrier<__safeDI_Built> {
		        public let oil: () -> __safeDI_Built

		        public init(oil: @escaping () -> __safeDI_Built) {
		            self.oil = oil
		        }
		    }

		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(oilOptionalBuilder: @escaping () -> (any Oil)?) {
		        @Sendable nonisolated func __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Garages_Piston.__safeDI_OilOptionalCarrier<__safeDI_Built> {
		            .init(oil: { __safeDI_builder() })
		        }
		        self.init(__safeDI_oilOptionalBuilder: __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional(oilOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_oilOptionalBuilder: __safeDI_OilOptionalCarrier<(any Oil)?>) {
		        let oil: (any Oil)? = __safeDI_oilOptionalBuilder.oil()
		        self.init(oil: oil)
		    }
		}

		public typealias __safeDI_Garages_Piston = Piston

		extension Piston {
		    public enum __safeDI_Piston_0CFC4946F581AF7A {}
		}
		""")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsHandWrittenInitializer_whenKeptInitializerTakesNoArgumentEither(configuresPlainInitializers: Bool) async {
		let text = Self.garageText(configuresPlainInitializers: configuresPlainInitializers)
			.replacingOccurrences(of: "public init(carBuilder: Instantiator<Car>) { self.carBuilder = carBuilder }", with: "public init(carBuilder: Instantiator<Car>) { self.carBuilder = carBuilder }\n\tpublic convenience init() { self.init(carBuilder: Instantiator { fatalError() }) }")
		let app = LibraryOwnTreeApp(name: "kept-initializer", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		await assertThrowsMultiModuleError(inModule: "Garages", diagnostics: { "\($0["Garages"]!["Garages.swift"]):24:2: error: SafeDI cannot generate the dependency tree of `Garage`: it declares `init()`, which can be called with the argument labels of its generated initializer, `init()`. Because the labels match, a call meant for one initializer can run the other instead, or the code can fail to compile. Remove this initializer, or give it a parameter that has no default value, so that `Garage()` can mean only the generated initializer." }) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `expression`, which code outside the library writes, to build in `text`’s modules what `expected`, which calls
	/// no generated initializer, builds. An app that leaves a place `nil` has a library type in the place of its root
	/// (`LibraryOwnTreeApp.withLibraryTypesForRoots`).
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expect(_ expression: String, toEqual expected: String, in text: String, oneModuleOf textOfOneModule: String? = nil, hasLibraryTypeForRoot: Bool = false, reversed: Bool) async throws {
		func app(of text: String) -> LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "kept-initializer", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: "kept-initializer", modules: (hasLibraryTypeForRoot ? app(of: text).withLibraryTypesForRoots : app(of: text)).modules(reversed: reversed), oneModule: app(of: textOfOneModule ?? text).oneModule(reversed: reversed).map(Self.spelledAsOneModule), probe: expected, splitProbe: expression, filesToDelete: &files)
	}

	/// The first line of each convenience initializer in `generatedCode`, below the lines of its comment.
	private static func initializers(in generatedCode: String) -> [String] {
		let lines = generatedCode.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
		return lines.indices.filter { lines[$0].hasPrefix("public convenience init(") }.map { index in
			let comment = lines[..<index].reversed().prefix { $0.hasPrefix("///") }.reversed()
			return (comment + [lines[index]]).joined(separator: "\n")
		}
	}

	/// `module`, which joins every module of an app, without their configurations, of which one module declares at most one, and
	/// without their names.
	private static func spelledAsOneModule(_ module: ModuleFixture) -> ModuleFixture {
		ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { source in
			source.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("#SafeDIConfiguration") }.joined(separator: "\n").replacingOccurrences(of: "Cars.", with: "")
		})
	}

	/// An initializer that SafeDI 2.4.6 gave `House`.
	enum HouseInitializer: CaseIterable {
		/// `Bolt` requires its window.
		case requiredPlace
		/// `Bolt` has its window only if available.
		case placeOnlyIfAvailable
		/// So it does, and `Passage` requires one.
		case placeOnlyIfAvailableBesideRequiredOne

		var call: String {
			switch self {
			case .requiredPlace: "House(windowSendableBuilder: { Glass() })"
			case .placeOnlyIfAvailable: "House(windowOptionalSendableBuilder: { Glass() })"
			case .placeOnlyIfAvailableBesideRequiredOne: "House(windowBuilder: { Glass() }, windowSendableBuilder: { Glass() }, windowOptionalSendableBuilder: { Glass() })"
			}
		}
	}

	/// `House` opens the loop from `Gate` through `Bolt` and `Pole` back to `Gate` on three ways, one of them in plain code alone.
	private static func houseText(of initializer: HouseInitializer) -> String {
		let (boltWindow, passageHasWindow) = switch initializer {
		case .requiredPlace: ("@Instantiated public let window: any Window", false)
		case .placeOnlyIfAvailable: ("@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", false)
		case .placeOnlyIfAvailableBesideRequiredOne: ("@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", true)
		}
		let boltWindowType = initializer == .requiredPlace ? "any Window" : "(any Window)?"
		return """
		// module: Core package: Shop
		public protocol Post: AnyObject, Sendable {}
		public protocol Latch: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Porch: Instantiable, @unchecked Sendable {
			public init(post: any Post) { self.post = post }
			@Instantiated public let post: any Post
		}
		@Instantiable(generateDependencyTree: true)
		public final class Gate: Instantiable, @unchecked Sendable {
			public init(latch: any Latch) { self.latch = latch }
			@Instantiated public let latch: any Latch
		}
		// module: Home package: Shop
		import Core
		#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
		@Instantiable
		public final class Passage: Instantiable, @unchecked Sendable {
			public init(gate: Instantiator<Gate>\(passageHasWindow ? ", window: any Window" : "")) { self.gate = gate\(passageHasWindow ? "; self.window = window" : "") }
			@Instantiated public let gate: Instantiator<Gate>
			\(passageHasWindow ? "@Instantiated public let window: any Window" : "")
		}
		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
			public init(gate: SendableInstantiator<Gate>) { self.gate = gate }
			@Instantiated public let gate: SendableInstantiator<Gate>
		}
		@Instantiable(fulfillingAdditionalTypes: [Post.self])
		public final class Pole: Instantiable, Post, @unchecked Sendable {
			public init(gate: SendableInstantiator<Gate>) { self.gate = gate }
			@Instantiated public let gate: SendableInstantiator<Gate>
		}
		@Instantiable(fulfillingAdditionalTypes: [Latch.self])
		public final class Bolt: Instantiable, Latch, @unchecked Sendable {
			public init(porch: Instantiator<Porch>, window: \(boltWindowType), passage: Instantiator<Passage>) { self.porch = porch; self.window = window; self.passage = passage }
			@Instantiated public let porch: Instantiator<Porch>
			\(boltWindow)
			@Instantiated public let passage: Instantiator<Passage>
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
			public init(passage: Passage, gate: Instantiator<Gate>, hall: Instantiator<Hall>) { self.passage = passage; self.gate = gate; self.hall = hall }
			@Instantiated public let passage: Passage
			@Instantiated public let gate: Instantiator<Gate>
			@Instantiated public let hall: Instantiator<Hall>
		}
		// module: App package: Shop
		import Core
		import Home
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Glass: Instantiable, Window, Sendable {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(house: House) { self.house = house }
			@Instantiated public let house: House
		}
		"""
	}

	/// `Cottage` opens, through its porch’s `Pole`, the loop of `Passage`, which leads back to itself in plain code and through
	/// a `Room` in a `@Sendable` function. A `Pole` also leads back to a `Porch`, through a `Hall`.
	private static func cottageText(windowIsRequired: Bool) -> String {
		let (window, windowType) = windowIsRequired ? ("@Instantiated public let window: any Window", "any Window") : ("@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", "(any Window)?")
		return """
		// module: Core package: Shop
		public protocol Post: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Porch: Instantiable, @unchecked Sendable {
			public init(post: any Post) { self.post = post }
			@Instantiated public let post: any Post
		}
		// module: Home package: Shop
		import Core
		#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
		@Instantiable
		public final class Passage: Instantiable, @unchecked Sendable {
			public init(window: \(windowType), room: SendableInstantiator<Room>, passage: Instantiator<Passage>) { self.window = window; self.room = room; self.passage = passage }
			\(window)
			@Instantiated public let room: SendableInstantiator<Room>
			@Instantiated public let passage: Instantiator<Passage>
		}
		@Instantiable
		public final class Room: Instantiable, @unchecked Sendable {
			public init(passage: Passage) { self.passage = passage }
			@Instantiated public let passage: Passage
		}
		@Instantiable(fulfillingAdditionalTypes: [Post.self])
		public final class Pole: Instantiable, Post, @unchecked Sendable {
			public init(hall: Instantiator<Hall>, passage: Instantiator<Passage>) { self.hall = hall; self.passage = passage }
			@Instantiated public let hall: Instantiator<Hall>
			@Instantiated public let passage: Instantiator<Passage>
		}
		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
			public init(porch: Instantiator<Porch>) { self.porch = porch }
			@Instantiated public let porch: Instantiator<Porch>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Cottage: Instantiable, @unchecked Sendable {
			public init(porch: Instantiator<Porch>) { self.porch = porch }
			@Instantiated public let porch: Instantiator<Porch>
		}
		// module: App package: Shop
		import Core
		import Home
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Glass: Instantiable, Window, Sendable {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(cottage: Cottage) { self.cottage = cottage }
			@Instantiated public let cottage: Cottage
		}
		"""
	}

	/// `Cottage` opens the loop of `Passage`, whose porch’s `Pole` leads back to it, in plain code and through a `Room` in a
	/// `@Sendable` function. `window` is the place of `Passage`, and of a `Shed` where `Cottage` opens one too.
	private static func cottageOfPassageAndRoomText(window: String, glassIsForwardedGrade: Bool, opensShed: Bool = false) -> String {
		let windowType = window.components(separatedBy: " let window: ")[1]
		let shed = """
		@Instantiable
		public final class Shed: Instantiable, @unchecked Sendable {
			public init(window: \(windowType)) { self.window = window }
			\(window)
		}
		"""
		return """
		// module: Core package: Shop
		public protocol Post: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		public final class Shutter: Window { public init() {} }
		@Instantiable(generateDependencyTree: true)
		public final class Porch: Instantiable, @unchecked Sendable {
			public init(post: any Post) { self.post = post }
			@Instantiated public let post: any Post
		}
		// module: Home package: Shop
		import Core
		#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
		@Instantiable
		public final class Passage: Instantiable, @unchecked Sendable {
			public init(window: \(windowType), porch: Instantiator<Porch>) { self.window = window; self.porch = porch }
			\(window)
			@Instantiated public let porch: Instantiator<Porch>
		}
		@Instantiable
		public final class Room: Instantiable, @unchecked Sendable {
			public init(passage: Passage) { self.passage = passage }
			@Instantiated public let passage: Passage
		}
		@Instantiable(fulfillingAdditionalTypes: [Post.self])
		public final class Pole: Instantiable, Post, @unchecked Sendable {
			public init(passage: Instantiator<Passage>) { self.passage = passage }
			@Instantiated public let passage: Instantiator<Passage>
		}
		\(opensShed ? shed : "")
		@Instantiable(generateDependencyTree: true)
		public final class Cottage: Instantiable, @unchecked Sendable {
			public init(\(opensShed ? "shed: Shed, " : "")passage: Passage, room: SendableInstantiator<Room>) { \(opensShed ? "self.shed = shed; " : "")self.passage = passage; self.room = room }
			\(opensShed ? "@Instantiated public let shed: Shed" : "")
			@Instantiated public let passage: Passage
			@Instantiated public let room: SendableInstantiator<Room>
		}
		// module: App package: Shop
		import Core
		import Home
		@Instantiable(fulfillingAdditionalTypes: [Window.self])
		public final class Glass: Instantiable, Window, Sendable {
			public init(\(glassIsForwardedGrade ? "grade: Int" : "")) { \(glassIsForwardedGrade ? "self.grade = grade" : "") }
			\(glassIsForwardedGrade ? "@Forwarded public let grade: Int" : "")
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(cottage: Cottage) { self.cottage = cottage }
			@Instantiated public let cottage: Cottage
		}
		"""
	}

	/// `Garage` leads to an `Oil` of `Piston`, beneath the level of `Motor`, and in a `@Sendable` function to one of `Can`. The
	/// builder of one of them forwards a value.
	private static func garageText(plainOneForwards: Bool) -> String {
		plainOneForwards ? garageText(pistonForwards: "Int", canForwards: nil) : garageText(pistonForwards: nil, canForwards: "Int")
	}

	/// The same, where `Piston`’s builder forwards a value of `pistonForwards`, or none, and `Can`’s one of `canForwards`.
	private static func garageText(pistonForwards: String?, canForwards: String?) -> String {
		let pistonType = pistonForwards.map { "ErasedInstantiator<\($0), any Oil>" } ?? "any Oil"
		let canType = canForwards.map { "SendableErasedInstantiator<\($0), any Oil>" } ?? "any Oil"
		return """
		// module: Cars package: Shop
		public protocol Drive: AnyObject {}
		@Instantiable(generateDependencyTree: true)
		public final class Car: Instantiable {
			public init(drive: any Drive) { self.drive = drive }
			@Instantiated public let drive: any Drive
		}
		// module: Motors package: Shop
		import Cars
		public protocol Engine: AnyObject {}
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Drive.self])
		public final class Motor: Instantiable, Drive {
			public init(engine: any Engine) { self.engine = engine }
			@Instantiated public let engine: any Engine
		}
		// module: Garages package: Shop
		import Cars
		import Motors
		#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
		public protocol Oil: AnyObject {}
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Engine.self])
		public final class Piston: Instantiable, Engine {
			public init(oil: \(pistonType)) { self.oil = oil }
			@Instantiated\(pistonForwards == nil ? "" : "(fulfilledByType: \"ThinOil\")") public let oil: \(pistonType)
		}
		@Instantiable
		public final class Can: Instantiable, @unchecked Sendable {
			public init(oil: \(canType)) { self.oil = oil }
			@Instantiated\(canForwards == nil ? "" : "(fulfilledByType: \"ThinOil\")") public let oil: \(canType)
		}
		@Instantiable(generateDependencyTree: true)
		public final class Garage: Instantiable {
			public init(carBuilder: Instantiator<Car>, canBuilder: SendableInstantiator<Can>) { self.carBuilder = carBuilder; self.canBuilder = canBuilder }
			@Instantiated public let carBuilder: Instantiator<Car>
			@Instantiated public let canBuilder: SendableInstantiator<Can>
		}
		"""
	}

	private static func garageText(configuresPlainInitializers: Bool, garageTakesArguments: Bool = false, garageHoldsCans: Bool = false, sparkAccess: String = "public", crankHasOwnTree: Bool = true) -> String {
		let configuration = configuresPlainInitializers ? "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)" : ""
		let garageInitializer = garageTakesArguments ? """
		public init(carBuilder: Instantiator<Car>, radio: any Radio, user: User) { self.carBuilder = carBuilder; self.radio = radio; self.user = user }
			@Instantiated public let radio: any Radio
			@Received public let user: User
		""" : garageHoldsCans ? """
		public init(carBuilder: Instantiator<Car>, canBuilder: SendableInstantiator<Can>) { self.carBuilder = carBuilder; self.canBuilder = canBuilder }
			@Instantiated public let canBuilder: SendableInstantiator<Can>
		""" : "public init(carBuilder: Instantiator<Car>) { self.carBuilder = carBuilder }"
		let can = garageHoldsCans ? """
		@Instantiable
		public final class Can: Instantiable, @unchecked Sendable {
			public init(oil: (any Oil)?) { self.oil = oil }
			@Instantiated(onlyIfAvailable: true) public let oil: (any Oil)?
		}

		""" : ""
		return """
		// module: Cars package: Shop
		public protocol Drive: AnyObject {}
		@Instantiable(generateDependencyTree: true)
		public final class Car: Instantiable {
			public init(drive: any Drive) { self.drive = drive }
			@Instantiated public let drive: any Drive
		}
		// module: Motors package: Shop
		import Cars
		public protocol Engine: AnyObject {}
		public protocol Starter: AnyObject {}
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Drive.self])
		public final class Motor: Instantiable, Drive {
			public init(engine: any Engine, starter: any Starter) { self.engine = engine; self.starter = starter }
			@Instantiated public let engine: any Engine
			@Instantiated public let starter: any Starter
		}
		// module: Garages package: Shop
		import Cars
		import Motors
		\(configuration)
		public protocol Oil: AnyObject {}
		\(sparkAccess) protocol Spark: AnyObject {}
		public protocol Radio: AnyObject {}
		@Instantiable
		public final class User: Instantiable {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Engine.self])
		public final class Piston: Instantiable, Engine {
			public init(oil: (any Oil)?) { self.oil = oil }
			@Instantiated(onlyIfAvailable: true) public let oil: (any Oil)?
		}
		@Instantiable(\(crankHasOwnTree ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [Starter.self])
		\(sparkAccess) final class Crank: Instantiable, Starter {
			\(sparkAccess) init(spark: (any Spark)?) { self.spark = spark }
			@Instantiated(onlyIfAvailable: true) \(sparkAccess) let spark: (any Spark)?
		}
		\(can)@Instantiable(generateDependencyTree: true)
		public final class Garage: Instantiable {
			\(garageInitializer)
			@Instantiated public let carBuilder: Instantiator<Car>
		}
		// module: Streets package: Shop
		import Garages
		\(configuration)
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable {
			public init(garage: Garage\(garageTakesArguments ? ", user: User" : "")) { self.garage = garage\(garageTakesArguments ? "; self.user = user" : "") }
			@Instantiated public let garage: Garage
			\(garageTakesArguments ? "@Received public let user: User" : "")
		}
		// module: App package: Shop
		import Cars
		import Garages
		import Motors
		import Streets
		@Instantiable(fulfillingAdditionalTypes: [Oil.self])
		public final class ThinOil: Instantiable, Oil {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [Spark.self])
		\(sparkAccess) final class Plug: Instantiable, Spark {
			\(sparkAccess) init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [Radio.self])
		public final class Tuner: Instantiable, Radio {
			public init(user: User) { self.user = user }
			@Received public let user: User
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(street: Street, user: User) { self.street = street; self.user = user }
			@Instantiated public let street: Street
			@Instantiated public let user: User
		}
		"""
	}

	private static let radioText = """
	// module: Cars package: Shop
	public protocol Drive: AnyObject {}
	public protocol Radio: AnyObject {}
	@Instantiable(generateDependencyTree: true)
	public final class Car: Instantiable {
		public init(drive: any Drive) { self.drive = drive }
		@Instantiated public let drive: any Drive
	}
	// module: Motors package: Shop
	import Cars
	public protocol Engine: AnyObject {}
	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Drive.self])
	public final class Motor: Instantiable, Drive {
		public init(engine: any Engine) { self.engine = engine }
		@Instantiated public let engine: any Engine
	}
	// module: Garages package: Shop
	import Cars
	import Motors
	#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
	public protocol Cars_Radio: AnyObject {}
	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Engine.self])
	public final class Piston: Instantiable, Engine {
		public init(radio: (any Cars_Radio)?) { self.radio = radio }
		@Instantiated(onlyIfAvailable: true) public let radio: (any Cars_Radio)?
	}
	@Instantiable(generateDependencyTree: true)
	public final class Garage: Instantiable {
		public init(carBuilder: Instantiator<Car>, radio: (any Cars.Radio)?) { self.carBuilder = carBuilder; self.radio = radio }
		@Instantiated public let carBuilder: Instantiator<Car>
		@Instantiated(onlyIfAvailable: true) public let radio: (any Cars.Radio)?
	}
	@Instantiable(generateDependencyTree: true)
	public final class PlainGarage: Instantiable {
		public init(carBuilder: Instantiator<Car>) { self.carBuilder = carBuilder }
		@Instantiated public let carBuilder: Instantiator<Car>
	}
	// module: Streets package: Shop
	import Cars
	import Garages
	#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
	@Instantiable(generateDependencyTree: true)
	public final class Street: Instantiable {
		public init(garage: PlainGarage, radio: (any Cars.Radio)?) { self.garage = garage; self.radio = radio }
		@Instantiated public let garage: PlainGarage
		@Instantiated(onlyIfAvailable: true) public let radio: (any Cars.Radio)?
	}
	// module: App package: Shop
	import Cars
	import Garages
	import Motors
	import Streets
	@Instantiable(fulfillingAdditionalTypes: [Cars.Radio.self])
	public final class Tuner: Instantiable, Cars.Radio {
		public init() {}
	}
	@Instantiable(fulfillingAdditionalTypes: [Cars_Radio.self])
	public final class PocketRadio: Instantiable, Cars_Radio {
		public init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(garage: Garage, street: Street) { self.garage = garage; self.street = street }
		@Instantiated public let garage: Garage
		@Instantiated public let street: Street
	}
	"""
}
