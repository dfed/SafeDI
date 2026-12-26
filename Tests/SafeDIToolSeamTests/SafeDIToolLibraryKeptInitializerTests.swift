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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesPlaceLeftNilAndItsCauseOnInitializers_whenPublicInitializerCannotTakeBuilderForIt() async throws {
		let app = LibraryOwnTreeApp(name: "kept-initializer", text: Self.garageText(configuresPlainInitializers: true, sparkAccess: "package"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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
		        @Sendable nonisolated func __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built> {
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
		                public let drive_engineBuilder: (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<Piston.__safeDI_OilOptionalCarrier<__safeDI_Built>>

		                public init(drive_engineBuilder: @escaping (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<Piston.__safeDI_OilOptionalCarrier<__safeDI_Built>>) {
		                    self.drive_engineBuilder = drive_engineBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let carBuilder_driveBuilder: (carBuilder_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(carBuilder_driveBuilder: @escaping (carBuilder_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.carBuilder_driveBuilder = carBuilder_driveBuilder
		            }
		        }
		    }

		    /// `spark` of `Crank` is `nil`: a `public` initializer can’t take a builder for it. `Crank`’s own `@Instantiable` declaration is `package`.
		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
		    public convenience init(oilOptionalBuilder: @escaping () -> (any Oil)?) {
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Garage.SafeDIScope_OilOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(carBuilder_driveBuilder: { _ in __safeDI_noScope_Car_SafeDICarrierScope_Drive({ __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Car_SafeDICarrierScope_Drive<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Car.__safeDI_DriveCarrier<__safeDI_Built> {
		            .init(drive: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Garage.SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(drive_engineBuilder: { _ in __safeDI_noScope_Motor_SafeDICarrierScope_Engine({ __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Motor_SafeDICarrierScope_Engine<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Motor.__safeDI_EngineCarrier<__safeDI_Built> {
		            .init(engine: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Piston.__safeDI_OilOptionalCarrier<__safeDI_Built> {
		            .init(oil: { __safeDI_builder() })
		        }
		        self.init(__safeDI_oilOptionalBuilder: __safeDI_noScope_Garage_SafeDIScope_OilOptional(oilOptionalBuilder))
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_oilOptionalBuilder: SafeDIScope_OilOptional.__safeDI_Builder<(any Oil)?>) {
		        @inline(never) func __safeDI_driveBuilder(up: Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>) -> Car.__safeDI_DriveCarrier<any Drive> {
		            .init(drive: { __safeDI_drive(up: up.drive().drive_engineBuilder(SafeDIScope_OilOptional.Motor_Scope.drive_engineBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_drive(up: Motor.__safeDI_EngineCarrier<Piston.__safeDI_OilOptionalCarrier<(any Oil)?>>) -> Motor {
		            _ = Motor.__safeDI_Motor_B6DF28B82C0BC58C.self // If this line does not compile, compile the code SafeDI generates for module Motors into Motors: under Bazel, add Motors’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Motor(__safeDI_engineBuilder: __safeDI_engineBuilder(up: up), __safeDI_starterBuilder: __safeDI_starterBuilder())
		        }
		        @inline(never) func __safeDI_engineBuilder(up: Motor.__safeDI_EngineCarrier<Piston.__safeDI_OilOptionalCarrier<(any Oil)?>>) -> Motor.__safeDI_EngineCarrier<any Engine> {
		            .init(engine: { __safeDI_engine(up: up.engine()) })
		        }
		        @inline(never) func __safeDI_engine(up: Piston.__safeDI_OilOptionalCarrier<(any Oil)?>) -> Piston {
		            _ = Piston.__safeDI_Piston_0CFC4946F581AF7A.self
		            return Piston(__safeDI_oilOptionalBuilder: up)
		        }
		        @inline(never) func __safeDI_starterBuilder() -> Motor.__safeDI_StarterCarrier<any Starter> {
		            .init(starter: { values_engine in __safeDI_starter() })
		        }
		        @inline(never) func __safeDI_starter() -> Crank {
		            _ = Crank.__safeDI_Crank_AAEF55CEB2AD31F9.self
		            return Crank(__safeDI_sparkOptionalBuilder: {
		                    @Sendable nonisolated func __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Crank.__safeDI_SparkOptionalCarrier<__safeDI_Built> {
		                        .init(spark: { __safeDI_builder() })
		                    }
		                    return __safeDI_noScope_Crank_SafeDICarrierScope_SparkOptional({ nil })
		                }())
		        }
		        @inline(never) func __safeDI_carBuilder(up: Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>) -> Car {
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
		        @Sendable nonisolated func __safeDI_noScope_Piston_SafeDICarrierScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Piston.__safeDI_OilOptionalCarrier<__safeDI_Built> {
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

		extension Piston {
		    public enum __safeDI_Piston_0CFC4946F581AF7A {}
		}
		""")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksForPublicPlaceBesidePackageOneOfItsType_whenTypeHasNoTreeOfItsOwn(reversed: Bool) async throws {
		// `Piston` is no library type here, so `Garage`’s own tree holds both of its places, and only `oil` can be asked for.
		try await expect(
			"""
			[Garage(), Root().garage].flatMap { garage in
				let piston = (garage.carBuilder.instantiate().drive as! Motor).engine as! Piston
				return [piston.oil as Any, piston.spark as Any]
			}
			""",
			toEqual: "[Oil?.none as Any, Spark?.none as Any, ThinOil() as Oil? as Any, Spark?.none as Any]",
			in: Self.plainPistonText,
			reversed: reversed,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesPlaceLeftNilAndItsCause_whenItsTypeHasPublicPlaceBesideItAndNoTreeOfItsOwn() async throws {
		let app = LibraryOwnTreeApp(name: "kept-initializer", text: Self.plainPistonText, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Garages"]?.generatedFiles["Garages.swift"] == generatedFileHeader + """
		#if canImport(Cars)
		import Cars
		#endif
		#if canImport(Motors)
		import Motors
		#endif

		extension Garage {
		    nonisolated public enum SafeDIScope_OilOptional {
		        nonisolated public struct carBuilder_driveBuilder_Values {}

		        nonisolated public enum Motor_Scope {
		            nonisolated public struct drive_engineBuilder_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let drive_engineBuilder: (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<SafeDIScope_OilOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(drive_engineBuilder: @escaping (drive_engineBuilder_Values) -> Motor.__safeDI_EngineCarrier<SafeDIScope_OilOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.drive_engineBuilder = drive_engineBuilder
		                }
		            }
		        }

		        nonisolated public enum Piston_Scope {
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
		            public let carBuilder_driveBuilder: (carBuilder_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(carBuilder_driveBuilder: @escaping (carBuilder_driveBuilder_Values) -> Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.carBuilder_driveBuilder = carBuilder_driveBuilder
		            }
		        }
		    }

		    /// `spark` of `Piston` is `nil`: a `public` initializer can’t take a builder for it. `Spark` is declared `package`.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_oilOptionalBuilder: SafeDIScope_OilOptional.__safeDI_Builder<(any Oil)?>) {
		        @inline(never) func __safeDI_driveBuilder(up: Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>) -> Car.__safeDI_DriveCarrier<any Drive> {
		            .init(drive: { __safeDI_drive(up: up.drive().drive_engineBuilder(SafeDIScope_OilOptional.Motor_Scope.drive_engineBuilder_Values())) })
		        }
		        @inline(never) func __safeDI_drive(up: Motor.__safeDI_EngineCarrier<SafeDIScope_OilOptional.Piston_Scope.__safeDI_Builder<(any Oil)?>>) -> Motor {
		            _ = Motor.__safeDI_Motor_0817A2442E3AC5C0.self // If this line does not compile, compile the code SafeDI generates for module Motors into Motors: under Bazel, add Motors’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Motor(__safeDI_engineBuilder: __safeDI_engineBuilder(up: up))
		        }
		        @inline(never) func __safeDI_engineBuilder(up: Motor.__safeDI_EngineCarrier<SafeDIScope_OilOptional.Piston_Scope.__safeDI_Builder<(any Oil)?>>) -> Motor.__safeDI_EngineCarrier<any Engine> {
		            .init(engine: { __safeDI_engine(up: up.engine()) })
		        }
		        @inline(never) func __safeDI_engine(up: SafeDIScope_OilOptional.Piston_Scope.__safeDI_Builder<(any Oil)?>) -> Piston {
		            let oil: (any Oil)? = up.oil(SafeDIScope_OilOptional.Piston_Scope.oil_Values())
		            let spark: (any Spark)? = nil
		            return Piston(oil: oil, spark: spark)
		        }
		        @inline(never) func __safeDI_carBuilder(up: Car.__safeDI_DriveCarrier<SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<(any Oil)?>>) -> Car {
		            _ = Car.__safeDI_Car_F4A6D0BBB9A45049.self // If this line does not compile, compile the code SafeDI generates for module Cars into Cars: under Bazel, add Cars’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Car(__safeDI_driveBuilder: __safeDI_driveBuilder(up: up))
		        }
		        let carBuilder = Instantiator<Car> {
		            __safeDI_carBuilder(up: __safeDI_oilOptionalBuilder.carBuilder_driveBuilder(SafeDIScope_OilOptional.carBuilder_driveBuilder_Values()))
		        }
		        self.init(carBuilder: carBuilder)
		    }

		    /// For code you write that gives no `oilOptionalBuilder`: every place that it builds is `nil`.
		    /// To give it, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`, and call the initializer that takes it.
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Garage.SafeDIScope_OilOptional.__safeDI_Builder<__safeDI_Built> {
		            .init(carBuilder_driveBuilder: { _ in __safeDI_noScope_Car_SafeDICarrierScope_Drive({ __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Car_SafeDICarrierScope_Drive<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Car.__safeDI_DriveCarrier<__safeDI_Built> {
		            .init(drive: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional_Motor_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Garage.SafeDIScope_OilOptional.Motor_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(drive_engineBuilder: { _ in __safeDI_noScope_Motor_SafeDICarrierScope_Engine({ __safeDI_noScope_Garage_SafeDIScope_OilOptional_Piston_Scope(__safeDI_builder) }) })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Motor_SafeDICarrierScope_Engine<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Motor.__safeDI_EngineCarrier<__safeDI_Built> {
		            .init(engine: { __safeDI_builder() })
		        }
		        @Sendable nonisolated func __safeDI_noScope_Garage_SafeDIScope_OilOptional_Piston_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Garage.SafeDIScope_OilOptional.Piston_Scope.__safeDI_Builder<__safeDI_Built> {
		            .init(oil: { _ in __safeDI_builder() })
		        }
		        self.init(__safeDI_oilOptionalBuilder: __safeDI_noScope_Garage_SafeDIScope_OilOptional({ nil }))
		    }
		}

		extension Garage {
		    public enum __safeDI_Garage_CBE2D65A19E05D3F {}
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
	/// no generated initializer, builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expect(_ expression: String, toEqual expected: String, in text: String, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "kept-initializer", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed).map(Self.spelledAsOneModule), probe: expected, splitProbe: expression, filesToDelete: &files)
	}

	/// `module`, which joins every module of an app, without their configurations, of which one module declares at most one, and
	/// without their names.
	private static func spelledAsOneModule(_ module: ModuleFixture) -> ModuleFixture {
		ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { source in
			source.split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("#SafeDIConfiguration") }.joined(separator: "\n").replacingOccurrences(of: "Cars.", with: "")
		})
	}

	private static func garageText(configuresPlainInitializers: Bool, garageTakesArguments: Bool = false, sparkAccess: String = "public") -> String {
		let configuration = configuresPlainInitializers ? "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)" : ""
		let garageInitializer = garageTakesArguments ? """
		public init(carBuilder: Instantiator<Car>, radio: any Radio, user: User) { self.carBuilder = carBuilder; self.radio = radio; self.user = user }
			@Instantiated public let radio: any Radio
			@Received public let user: User
		""" : "public init(carBuilder: Instantiator<Car>) { self.carBuilder = carBuilder }"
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
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Starter.self])
		\(sparkAccess) final class Crank: Instantiable, Starter {
			\(sparkAccess) init(spark: (any Spark)?) { self.spark = spark }
			@Instantiated(onlyIfAvailable: true) \(sparkAccess) let spark: (any Spark)?
		}
		@Instantiable(generateDependencyTree: true)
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

	/// `Piston`, which has no tree of its own, has a `package` place beside a `public` one.
	private static let plainPistonText = """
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
	public protocol Oil: AnyObject {}
	package protocol Spark: AnyObject {}
	@Instantiable(fulfillingAdditionalTypes: [Engine.self])
	public final class Piston: Instantiable, Engine {
		package init(oil: (any Oil)?, spark: (any Spark)?) { self.oil = oil; self.spark = spark }
		@Instantiated(onlyIfAvailable: true) public let oil: (any Oil)?
		@Instantiated(onlyIfAvailable: true) package let spark: (any Spark)?
	}
	@Instantiable(generateDependencyTree: true)
	public final class Garage: Instantiable {
		public init(carBuilder: Instantiator<Car>) { self.carBuilder = carBuilder }
		@Instantiated public let carBuilder: Instantiator<Car>
	}
	// module: App package: Shop
	import Cars
	import Garages
	import Motors
	@Instantiable(fulfillingAdditionalTypes: [Oil.self])
	public final class ThinOil: Instantiable, Oil {
		public init() {}
	}
	@Instantiable(fulfillingAdditionalTypes: [Spark.self])
	package final class Plug: Instantiable, Spark {
		package init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(garage: Garage) { self.garage = garage }
		@Instantiated public let garage: Garage
	}
	"""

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
