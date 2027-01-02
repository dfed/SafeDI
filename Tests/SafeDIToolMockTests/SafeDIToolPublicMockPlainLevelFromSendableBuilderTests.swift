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
@testable import SafeDIToolTestSupport

/// A public mock whose loop leads back to its first type through a plain builder and a `Sendable` one. `Feature`’s `Room`
/// opens `Kit`’s `Front` through a `SendableInstantiator` and `Kit`’s `Back` through an `Instantiator`, whose places
/// `Hallway` and `Porch` fill with a `Room` again. `Porch` has the place `window`, which nothing in `Feature` provides.
/// Where a `Room` is opened by a builder, `mock()` takes one builder for `window`, a `@Sendable` one, which `House`’s own
/// `Room` reads outside any `@Sendable` function too. Where it is held by value, `mock()` takes a plain one as well.
/// `Front` and `Back` have `internal` initializers, so `House`’s mock calls theirs.
struct SafeDIToolPublicMockPlainLevelFromSendableBuilderTests: ~Copyable {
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

	/// What SafeDI 2.4.6 builds too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Reads values, which are printed only when compile verification is enabled"), arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoundWithSendableBuilder_whenRoomIsOpenedByBuilder(isWindowRequired: Bool, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: isWindowRequired, isRoomOpenedByBuilder: true, reversed: reversed),
			showing: Self.program(calling: Self.mock(passing: [isWindowRequired ? "windowSendableBuilder" : "windowOptionalSendableBuilder"])),
			printed: """
			the window behind the room’s back = Pane#1
			and behind that room’s = Pane#2
			behind the back of the room behind its front = Pane#3
			and of the room behind that one’s front = Pane#4
			behind the back of a room behind back and front = Pane#5
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// Each `Room` stands inside a `@Sendable` function, so the mock takes the `Sendable` builder alone and reads each level from
	/// it, as SafeDI 2.4.6’s does.
	@Test(.enabled(if: compileVerificationIsEnabled, "Reads values, which are printed only when compile verification is enabled"), arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRoundWithSendableBuilder_whenHouseOpensItsRoomByOneToo(isWindowRequired: Bool, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: isWindowRequired, isRoomOpenedByBuilder: true, roomOfHouse: "SendableInstantiator<Room>", reversed: reversed),
			showing: Self.program(calling: Self.mock(passing: [isWindowRequired ? "windowSendableBuilder" : "windowOptionalSendableBuilder"])),
			printed: """
			the window behind the room’s back = Pane#1
			and behind that room’s = Pane#2
			behind the back of the room behind its front = Pane#3
			and of the room behind that one’s front = Pane#4
			behind the back of a room behind back and front = Pane#5
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// Code outside every `@Sendable` function builds a window with the plain builder. The code that SafeDI 2.4.6 writes for
	/// this mock doesn’t compile.
	@Test(.enabled(if: compileVerificationIsEnabled, "Reads values, which are printed only when compile verification is enabled"), arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRound_whenRoomIsHeldByValue(isWindowRequired: Bool, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: isWindowRequired, isRoomOpenedByBuilder: false, reversed: reversed),
			showing: Self.program(calling: Self.mock(passing: isWindowRequired ? ["windowBuilder", "windowSendableBuilder"] : ["windowOptionalBuilder", "windowOptionalSendableBuilder"])),
			printed: """
			the window behind the room’s back = PlainPane#1
			and behind that room’s = Pane#1
			behind the back of the room behind its front = Pane#2
			and of the room behind that one’s front = Pane#3
			behind the back of a room behind back and front = Pane#4
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// A window whose builder the test leaves out is `nil`, and no other builder stands in for it. The plain builder makes the
	/// first room’s window alone: the rooms after it are reached through a loop that a `Sendable` builder is part of.
	@Test(.enabled(if: compileVerificationIsEnabled, "Reads values, which are printed only when compile verification is enabled"), arguments: [
		([], ["nil", "nil", "nil", "nil", "nil"]),
		(["windowOptionalBuilder"], ["PlainPane#1", "nil", "nil", "nil", "nil"]),
		(["windowOptionalSendableBuilder"], ["Pane#1", "Pane#2", "Pane#3", "Pane#4", "Pane#5"]),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesWindowsNil_whenBuilderForThemIsLeftOut(passed: (builders: [String], windows: [String]), reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: false, isRoomOpenedByBuilder: false, reversed: reversed),
			showing: Self.program(calling: Self.mock(passing: passed.builders)),
			printed: """
			the window behind the room’s back = \(passed.windows[0])
			and behind that room’s = \(passed.windows[1])
			behind the back of the room behind its front = \(passed.windows[2])
			and of the room behind that one’s front = \(passed.windows[3])
			behind the back of a room behind back and front = \(passed.windows[4])
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// `Hallway`, on the way through the `Sendable` builder, has a `window` of its own too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Reads values, which are printed only when compile verification is enabled"), arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowsOfBothWays_whenHallwayHasOneToo(isRoomOpenedByBuilder: Bool, reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: false, isRoomOpenedByBuilder: isRoomOpenedByBuilder, hasWindowOfHallway: true, reversed: reversed),
			showing: Self.program(calling: Self.mock(passing: isRoomOpenedByBuilder ? ["windowOptionalSendableBuilder"] : ["windowOptionalBuilder", "windowOptionalSendableBuilder"])) + """

			walk.show("the window behind the room’s front", hallway(of: room).window as Any)
			walk.show("and behind that room’s", hallway(of: roomBehindFront(of: room)).window as Any)
			walk.show("behind the front of the room behind its back", hallway(of: opened(porch(of: room).room)).window as Any)
			""",
			printed: isRoomOpenedByBuilder ? """
			the window behind the room’s back = Pane#1
			and behind that room’s = Pane#2
			behind the back of the room behind its front = Pane#3
			and of the room behind that one’s front = Pane#4
			behind the back of a room behind back and front = Pane#5
			the window behind the room’s front = Pane#6
			and behind that room’s = Pane#7
			behind the front of the room behind its back = Pane#8
			""" : """
			the window behind the room’s back = PlainPane#1
			and behind that room’s = Pane#1
			behind the back of the room behind its front = Pane#2
			and of the room behind that one’s front = Pane#3
			behind the back of a room behind back and front = Pane#4
			the window behind the room’s front = Pane#5
			and behind that room’s = Pane#6
			behind the front of the room behind its back = Pane#7
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// The `Room` that an override builds is handed builders whose windows the test’s builder makes.
	@Test(.enabled(if: compileVerificationIsEnabled, "Reads values, which are printed only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWindowOfEveryRound_whenOverrideBuildsTheFirstRoom(reversed: Bool) async throws {
		try await expectReleasedValues(
			of: Self.modules(isWindowRequired: false, isRoomOpenedByBuilder: true, reversed: reversed),
			showing: """
			var overriddenRooms = 0
			\(Self.program(calling: Self.mock(passing: ["windowOptionalSendableBuilder"], overriding: ".init(room: .init({ \(reversed ? "front, back" : "back, front") in overriddenRooms += 1; return Room(\(reversed ? "front: front, back: back" : "back: back, front: front")) }))")))
			walk.show("rooms the override built", overriddenRooms)
			""",
			printed: """
			the window behind the room’s back = Pane#1
			and behind that room’s = Pane#2
			behind the back of the room behind its front = Pane#3
			and of the room behind that one’s front = Pane#4
			behind the back of a room behind back and front = Pane#5
			rooms the override built = 1
			""",
			filesToDelete: &filesToDelete,
		)
	}

	/// The plain level leaves out the `lamp` that `Room` would hand it, so an app’s mock whose window reads that `lamp` is refused.
	/// SafeDI 2.4.6 refuses it too.
	@Test(arguments: [false, true])
	mutating func generate_throwsError_whenTheWindowReadsValueOfTheRoomThatThePlainLevelLeavesOut(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Pane.swift"]):9:5: error: `Pane` receives `lamp: Lamp`, which `Room` declares outside the `@Sendable` function that builds `yard: any Yard`, and SafeDI hands the builder for `Porch`’s `window: any Window` (`window` of `windowSendableBuilder`) only what that function binds. Move `Pane` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Room.swift"]):\(reversed ? 13 : 11):5: note: `Room` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(isWindowRequired: true, isRoomOpenedByBuilder: true, hasLampOfRoom: true, reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The mock binds the plain level once and hands it to each of its rooms.
	@Test
	mutating func generate_bindsThePlainLevelOnce_whenHouseHoldsTwoRooms() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(isWindowRequired: true, isRoomOpenedByBuilder: true, reversed: false, roomCount: 2), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if canImport(Kit)
		import Kit
		#endif

		extension House {
		    nonisolated public enum SafeDIScope_Window {
		        nonisolated public struct room_Values {}

		        nonisolated public struct room1_Values {
		            public let room: Room
		        }

		        nonisolated public enum Room_Scope {
		            nonisolated public struct back_yardBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let back_yardBuilder: (back_yardBuilder_Values) -> __safeDI_Kit_Back.__safeDI_YardCarrier<SafeDIScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(back_yardBuilder: @escaping (back_yardBuilder_Values) -> __safeDI_Kit_Back.__safeDI_YardCarrier<SafeDIScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.back_yardBuilder = back_yardBuilder
		                }
		            }
		        }

		        nonisolated public enum Porch_Scope {
		            nonisolated public struct window_Values {
		                public let room: Instantiator<Room>
		            }

		            nonisolated public struct room_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let window: (window_Values) -> __safeDI_Built
		                public let room: (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(window: @escaping (window_Values) -> __safeDI_Built, room: @escaping (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.window = window
		                    self.room = room
		                }
		            }
		        }

		        nonisolated public enum Hallway_Scope {
		            nonisolated public struct room_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let room: (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(room: @escaping (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.room = room
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let room: (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>
		            public let room1: (room1_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(room: @escaping (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>, room1: @escaping (room1_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.room = room
		                self.room1 = room1
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_Window {
		        nonisolated public struct room_Sendable_Values: Sendable {}

		        nonisolated public struct room1_Sendable_Values: Sendable {}

		        nonisolated public enum Room_Scope {
		            nonisolated public struct back_yardBuilder_Sendable_Values: Sendable { public init() {} }

		            nonisolated public struct front_hallBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct front_hallBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let back_yardBuilder_Sendable: @Sendable (back_yardBuilder_Sendable_Values) -> SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>
		                public let front_hallBuilder: @Sendable (front_hallBuilder_Values) -> __safeDI_Kit_Front.__safeDI_HallCarrier<SafeDIScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let front_hallBuilder_Sendable: @Sendable (front_hallBuilder_Sendable_Values) -> SafeDISendableScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(back_yardBuilder_Sendable: @escaping @Sendable (back_yardBuilder_Sendable_Values) -> SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>, front_hallBuilder: @escaping @Sendable (front_hallBuilder_Values) -> __safeDI_Kit_Front.__safeDI_HallCarrier<SafeDIScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>>, front_hallBuilder_Sendable: @escaping @Sendable (front_hallBuilder_Sendable_Values) -> SafeDISendableScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.back_yardBuilder_Sendable = back_yardBuilder_Sendable
		                    self.front_hallBuilder = front_hallBuilder
		                    self.front_hallBuilder_Sendable = front_hallBuilder_Sendable
		                }
		            }
		        }

		        nonisolated public enum Porch_Scope {
		            nonisolated public struct room_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.room_Sendable = room_Sendable
		                }
		            }
		        }

		        nonisolated public enum Hallway_Scope {
		            nonisolated public struct room_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.room_Sendable = room_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>
		            public let room1_Sendable: @Sendable (room1_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>, room1_Sendable: @escaping @Sendable (room1_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.room_Sendable = room_Sendable
		                self.room1_Sendable = room1_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowBuilder: SafeDIScope_Window.__safeDI_Builder<any Window>, __safeDI_windowSendableBuilder: SafeDISendableScope_Window.__safeDI_Builder<any Window>) {
		        @inline(never) func __safeDI_room(up: SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<any Window>, up_above: SafeDIScope_Window.Room_Scope.__safeDI_Builder<any Window>) -> Room {
		            let up_back_yardBuilder_Sendable = up.back_yardBuilder_Sendable(SafeDISendableScope_Window.Room_Scope.back_yardBuilder_Sendable_Values())
		            let back = Instantiator<Back> {
		                __safeDI_back(up: up_above.back_yardBuilder(SafeDIScope_Window.Room_Scope.back_yardBuilder_Values()), up_above: up_back_yardBuilder_Sendable)
		            }
		            let up_front_hallBuilder = up.front_hallBuilder
		            let up_front_hallBuilder_Sendable = up.front_hallBuilder_Sendable
		            let front = SendableInstantiator<Front> {
		                __safeDI_front(up: up_front_hallBuilder(SafeDISendableScope_Window.Room_Scope.front_hallBuilder_Values()), up_above: up_front_hallBuilder_Sendable(SafeDISendableScope_Window.Room_Scope.front_hallBuilder_Sendable_Values()))
		            }
		            return Room(back: back, front: front)
		        }
		        @inline(never) func __safeDI_back(up: __safeDI_Kit_Back.__safeDI_YardCarrier<SafeDIScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back {
		            _ = Back.__safeDI_Back_BA37BE928DEEF990.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Back(__safeDI_yardBuilder: __safeDI_yardBuilder(up: up, up_above: up_above))
		        }
		        @inline(never) func __safeDI_yardBuilder(up: __safeDI_Kit_Back.__safeDI_YardCarrier<SafeDIScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> __safeDI_Kit_Back.__safeDI_YardCarrier<any Yard> {
		            .init(yard: { __safeDI_yard(up: up.yard(), up_above: up_above) })
		        }
		        @inline(never) func __safeDI_yard(up: SafeDIScope_Window.Porch_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Porch {
		            let up_room = up.room(SafeDIScope_Window.Porch_Scope.room_Values())
		            let room = Instantiator<Room> {
		                __safeDI_room(up: up_above.room_Sendable(SafeDISendableScope_Window.Porch_Scope.room_Sendable_Values()), up_above: up_room)
		            }
		            let window: any Window = up.window(SafeDIScope_Window.Porch_Scope.window_Values(room: room))
		            return Porch(window: window, room: room)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_front(up: __safeDI_Kit_Front.__safeDI_HallCarrier<SafeDIScope_Window.Hallway_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Hallway_Scope.__safeDI_Builder<any Window>) -> Front {
		            _ = Front.__safeDI_Front_056564681579CF1C.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Front(__safeDI_hallBuilder: __safeDI_hallBuilder(up: up, up_above: up_above))
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_hallBuilder(up: __safeDI_Kit_Front.__safeDI_HallCarrier<SafeDIScope_Window.Hallway_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Hallway_Scope.__safeDI_Builder<any Window>) -> __safeDI_Kit_Front.__safeDI_HallCarrier<any Hall> {
		            .init(hall: { __safeDI_hall(up: up.hall(), up_above: up_above) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_hall(up: SafeDIScope_Window.Hallway_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Hallway_Scope.__safeDI_Builder<any Window>) -> Hallway {
		            let room = Instantiator<Room> {
		                __safeDI_room_(up: up.room(SafeDIScope_Window.Hallway_Scope.room_Values()), up_above: up_above.room_Sendable(SafeDISendableScope_Window.Hallway_Scope.room_Sendable_Values()))
		            }
		            return Hallway(room: room)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_room_(up: SafeDIScope_Window.Room_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<any Window>) -> Room {
		            let up_above_back_yardBuilder_Sendable = up_above.back_yardBuilder_Sendable(SafeDISendableScope_Window.Room_Scope.back_yardBuilder_Sendable_Values())
		            let back = Instantiator<Back> {
		                __safeDI_back_(up: up.back_yardBuilder(SafeDIScope_Window.Room_Scope.back_yardBuilder_Values()), up_above: up_above_back_yardBuilder_Sendable)
		            }
		            let up_above_front_hallBuilder = up_above.front_hallBuilder
		            let up_above_front_hallBuilder_Sendable = up_above.front_hallBuilder_Sendable
		            let front = SendableInstantiator<Front> {
		                __safeDI_front(up: up_above_front_hallBuilder(SafeDISendableScope_Window.Room_Scope.front_hallBuilder_Values()), up_above: up_above_front_hallBuilder_Sendable(SafeDISendableScope_Window.Room_Scope.front_hallBuilder_Sendable_Values()))
		            }
		            return Room(back: back, front: front)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_back_(up: __safeDI_Kit_Back.__safeDI_YardCarrier<SafeDIScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back {
		            _ = Back.__safeDI_Back_BA37BE928DEEF990.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Back(__safeDI_yardBuilder: __safeDI_yardBuilder_(up: up, up_above: up_above))
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_yardBuilder_(up: __safeDI_Kit_Back.__safeDI_YardCarrier<SafeDIScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> __safeDI_Kit_Back.__safeDI_YardCarrier<any Yard> {
		            .init(yard: { __safeDI_yard_(up: up.yard(), up_above: up_above) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_yard_(up: SafeDIScope_Window.Porch_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Porch {
		            let up_room = up.room(SafeDIScope_Window.Porch_Scope.room_Values())
		            let room = Instantiator<Room> {
		                __safeDI_room_(up: up_room, up_above: up_above.room_Sendable(SafeDISendableScope_Window.Porch_Scope.room_Sendable_Values()))
		            }
		            let window: any Window = up.window(SafeDIScope_Window.Porch_Scope.window_Values(room: room))
		            return Porch(window: window, room: room)
		        }
		        let room: Room = __safeDI_room(up: __safeDI_windowSendableBuilder.room_Sendable(SafeDISendableScope_Window.room_Sendable_Values()), up_above: __safeDI_windowBuilder.room(SafeDIScope_Window.room_Values()))
		        let room1: Room = __safeDI_room(up: __safeDI_windowSendableBuilder.room1_Sendable(SafeDISendableScope_Window.room1_Sendable_Values()), up_above: __safeDI_windowBuilder.room1(SafeDIScope_Window.room1_Values(room: room)))
		        self.init(room: room, room1: room1)
		    }
		}

		public typealias __safeDI_Feature_House = House

		extension House {
		    public enum __safeDI_House_F0CD83C47F294D6A {}
		}

		#if DEBUG
		extension House {
		    nonisolated public enum SafeDIMockScope_Window {
		        nonisolated public enum Porch_Scope {
		            nonisolated public struct window_Values {}

		            nonisolated public struct room_Values {
		                public let window: any Window
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let window: (window_Values) -> __safeDI_Built
		                public let room: (room_Values) -> SafeDIMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(window: @escaping (window_Values) -> __safeDI_Built, room: @escaping (room_Values) -> SafeDIMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.window = window
		                    self.room = room
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(window: { _ in __safeDI_builder() }, room: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Hallway_Scope {
		            nonisolated public struct room_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let room: (room_Values) -> SafeDIMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(room: @escaping (room_Values) -> SafeDIMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.room = room
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(room: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Room_Scope {
		            nonisolated public struct back_yardBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let back_yardBuilder: (back_yardBuilder_Values) -> Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(back_yardBuilder: @escaping (back_yardBuilder_Values) -> Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.back_yardBuilder = back_yardBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(back_yardBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
		                }
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableMockScope_Window {
		        nonisolated public struct room_Sendable_Values: Sendable {}

		        nonisolated public struct room1_Sendable_Values: Sendable {}

		        nonisolated public enum Room_Scope {
		            nonisolated public struct back_yardBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct back_yardBuilder_Sendable_Values: Sendable { public init() {} }

		            nonisolated public struct front_hallBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct front_hallBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let back_yardBuilder: @Sendable (back_yardBuilder_Values) -> Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let back_yardBuilder_Sendable: @Sendable (back_yardBuilder_Sendable_Values) -> SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>
		                public let front_hallBuilder: @Sendable (front_hallBuilder_Values) -> Front.SafeDIMockScope_Hall.__safeDI_Builder<SafeDIMockScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let front_hallBuilder_Sendable: @Sendable (front_hallBuilder_Sendable_Values) -> SafeDISendableMockScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(back_yardBuilder: @escaping @Sendable (back_yardBuilder_Values) -> Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>>, back_yardBuilder_Sendable: @escaping @Sendable (back_yardBuilder_Sendable_Values) -> SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<__safeDI_Built>, front_hallBuilder: @escaping @Sendable (front_hallBuilder_Values) -> Front.SafeDIMockScope_Hall.__safeDI_Builder<SafeDIMockScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>>, front_hallBuilder_Sendable: @escaping @Sendable (front_hallBuilder_Sendable_Values) -> SafeDISendableMockScope_Window.Hallway_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.back_yardBuilder = back_yardBuilder
		                    self.back_yardBuilder_Sendable = back_yardBuilder_Sendable
		                    self.front_hallBuilder = front_hallBuilder
		                    self.front_hallBuilder_Sendable = front_hallBuilder_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(back_yardBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, back_yardBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, front_hallBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) }, front_hallBuilder_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Porch_Scope {
		            nonisolated public struct room_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.room_Sendable = room_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(room_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Hallway_Scope {
		            nonisolated public struct room_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.room_Sendable = room_Sendable
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                    self.init(room_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>
		            public let room1_Sendable: @Sendable (room1_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>, room1_Sendable: @escaping @Sendable (room1_Sendable_Values) -> SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.room_Sendable = room_Sendable
		                self.room1_Sendable = room1_Sendable
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
		                self.init(room_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) }, room1_Sendable: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            room: __safeDI_Feature_Room_MockConfiguration = .init(),
		            room1: __safeDI_Feature_Room_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                room: room,
		                room1: room1
		            )
		        }

		        public var room: __safeDI_Feature_Room_MockConfiguration { __safeDI_storage.room }
		        public var room1: __safeDI_Feature_Room_MockConfiguration { __safeDI_storage.room1 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                room: __safeDI_Feature_Room_MockConfiguration,
		                room1: __safeDI_Feature_Room_MockConfiguration
		            ) {
		                self.room = room
		                self.room1 = room1
		            }

		            let room: __safeDI_Feature_Room_MockConfiguration
		            let room1: __safeDI_Feature_Room_MockConfiguration
		        }
		    }

		    public static func mock(
		        windowSendableBuilder: @escaping @Sendable () -> any Window,
		        hallSendableBuilder: (@Sendable () -> any Hall)? = nil,
		        yardBuilder: (() -> any Yard)? = nil,
		        yardSendableBuilder: (@Sendable () -> any Yard)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> House {
		        House.__safeDI_mock(windowSendableBuilder: .init(__safeDI_noScope: windowSendableBuilder), hallSendableBuilder: hallSendableBuilder, yardBuilder: yardBuilder, yardSendableBuilder: yardSendableBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        windowSendableBuilder __safeDI_windowSendableBuilder: House.SafeDISendableMockScope_Window.__safeDI_Builder<any Window>,
		        hallSendableBuilder __safeDI_hallSendableBuilder: (@Sendable () -> any Hall)? = nil,
		        yardBuilder __safeDI_yardBuilder: (() -> any Yard)? = nil,
		        yardSendableBuilder __safeDI_yardSendableBuilder: (@Sendable () -> any Yard)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> House {
		        func __safeDI_room(up: SafeDIMockScope_Window.Room_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<any Window>, safeDIOverrides: __safeDI_Feature_Room_MockConfiguration) -> Room {
		            let up_above_back_yardBuilder_Sendable = up_above.back_yardBuilder_Sendable(SafeDISendableMockScope_Window.Room_Scope.back_yardBuilder_Sendable_Values())
		            let back = Instantiator<Back> {
		                __safeDI_back(up: up.back_yardBuilder(SafeDIMockScope_Window.Room_Scope.back_yardBuilder_Values()), up_above: up_above_back_yardBuilder_Sendable)
		            }
		            let __safeDI_front__overrides = safeDIOverrides.front
		            let up_above_front_hallBuilder_Sendable = up_above.front_hallBuilder_Sendable
		            let front = SendableInstantiator<Front> {
		                __safeDI_front_(up: up_above_front_hallBuilder_Sendable(SafeDISendableMockScope_Window.Room_Scope.front_hallBuilder_Sendable_Values()), safeDIBuilder: __safeDI_front__overrides)
		            }
		            return Room.__safeDI_init(back: back, front: front, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_back(up: Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back {
		            _ = Back.__safeDI_Back_mock_FD74E83A8C849129.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Back.__safeDI_mock(yardBuilder: __safeDI_yardBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_yardBuilder_(up: up, up_above: up_above))
		        }
		        func __safeDI_yardBuilder_(up: Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back.SafeDIMockScope_Yard.__safeDI_Builder<any Yard> {
		            .init(yard: { values in __safeDI_yard(up: up.yard(values), up_above: up_above) })
		        }
		        func __safeDI_yard(up: SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Porch {
		            let window: any Window = up.window(SafeDIMockScope_Window.Porch_Scope.window_Values())
		            let room = Instantiator<Room> {
		                __safeDI_room_(up: up_above.room_Sendable(SafeDISendableMockScope_Window.Porch_Scope.room_Sendable_Values()))
		            }
		            return Porch(window: window, room: room)
		        }
		        func __safeDI_room_(up: SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<any Window>) -> Room {
		            let up_back_yardBuilder = up.back_yardBuilder(SafeDISendableMockScope_Window.Room_Scope.back_yardBuilder_Values())
		            let up_back_yardBuilder_Sendable = up.back_yardBuilder_Sendable(SafeDISendableMockScope_Window.Room_Scope.back_yardBuilder_Sendable_Values())
		            let back = Instantiator<Back> {
		                __safeDI_back_(up: up_back_yardBuilder, up_above: up_back_yardBuilder_Sendable)
		            }
		            let up_front_hallBuilder_Sendable = up.front_hallBuilder_Sendable
		            let front = SendableInstantiator<Front> {
		                __safeDI_front(up: up_front_hallBuilder_Sendable(SafeDISendableMockScope_Window.Room_Scope.front_hallBuilder_Sendable_Values()))
		            }
		            return Room(back: back, front: front)
		        }
		        func __safeDI_back_(up: Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back {
		            _ = Back.__safeDI_Back_mock_FD74E83A8C849129.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Back.__safeDI_mock(yardBuilder: __safeDI_yardBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_yardSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_yardBuilder_(up: up, up_above: up_above))
		        }
		        @Sendable nonisolated func __safeDI_front(up: SafeDISendableMockScope_Window.Hallway_Scope.__safeDI_Builder<any Window>) -> Front {
		            _ = Front.__safeDI_Front_mock_56AC24C0138B6E80.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Front.__safeDI_mock(hallBuilder: __safeDI_hallSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_hallBuilder(up: up))
		        }
		        @Sendable nonisolated func __safeDI_hallBuilder(up: SafeDISendableMockScope_Window.Hallway_Scope.__safeDI_Builder<any Window>) -> Front.SafeDIMockScope_Hall.__safeDI_Builder<any Hall> {
		            .init(hall: { _ in __safeDI_hall(up: up) })
		        }
		        @Sendable nonisolated func __safeDI_hall(up: SafeDISendableMockScope_Window.Hallway_Scope.__safeDI_Builder<any Window>) -> Hallway {
		            let room = Instantiator<Room> {
		                __safeDI_room_3(up: up.room_Sendable(SafeDISendableMockScope_Window.Hallway_Scope.room_Sendable_Values()))
		            }
		            return Hallway(room: room)
		        }
		        @Sendable nonisolated func __safeDI_room_3(up: SafeDISendableMockScope_Window.Room_Scope.__safeDI_Builder<any Window>) -> Room {
		            let up_back_yardBuilder = up.back_yardBuilder(SafeDISendableMockScope_Window.Room_Scope.back_yardBuilder_Values())
		            let up_back_yardBuilder_Sendable = up.back_yardBuilder_Sendable(SafeDISendableMockScope_Window.Room_Scope.back_yardBuilder_Sendable_Values())
		            let back = Instantiator<Back> {
		                __safeDI_back_3(up: up_back_yardBuilder, up_above: up_back_yardBuilder_Sendable)
		            }
		            let up_front_hallBuilder_Sendable = up.front_hallBuilder_Sendable
		            let front = SendableInstantiator<Front> {
		                __safeDI_front(up: up_front_hallBuilder_Sendable(SafeDISendableMockScope_Window.Room_Scope.front_hallBuilder_Sendable_Values()))
		            }
		            return Room(back: back, front: front)
		        }
		        @Sendable nonisolated func __safeDI_back_3(up: Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back {
		            _ = Back.__safeDI_Back_mock_FD74E83A8C849129.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Back.__safeDI_mock(yardBuilder: __safeDI_yardSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_yardBuilder_3(up: up, up_above: up_above))
		        }
		        @Sendable nonisolated func __safeDI_yardBuilder_3(up: Back.SafeDIMockScope_Yard.__safeDI_Builder<SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Back.SafeDIMockScope_Yard.__safeDI_Builder<any Yard> {
		            .init(yard: { values in __safeDI_yard_(up: up.yard(values), up_above: up_above) })
		        }
		        @Sendable nonisolated func __safeDI_yard_(up: SafeDIMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableMockScope_Window.Porch_Scope.__safeDI_Builder<any Window>) -> Porch {
		            let window: any Window = up.window(SafeDIMockScope_Window.Porch_Scope.window_Values())
		            let room = Instantiator<Room> {
		                __safeDI_room_3(up: up_above.room_Sendable(SafeDISendableMockScope_Window.Porch_Scope.room_Sendable_Values()))
		            }
		            return Porch(window: window, room: room)
		        }
		        @Sendable nonisolated func __safeDI_front_(up: SafeDISendableMockScope_Window.Hallway_Scope.__safeDI_Builder<any Window>, safeDIBuilder: ((@escaping () -> any Hall) -> Front)?) -> Front {
		            _ = Front.__safeDI_Front_mock_56AC24C0138B6E80.self // If this line does not compile, compile the code SafeDI generates for module Kit into Kit: under Bazel, add Kit’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let __safeDI_hallSendableBuilder { __safeDI_hallSendableBuilder() } else { __safeDI_hall(up: up) } }) } else { Front.__safeDI_mock(hallBuilder: __safeDI_hallSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_hallBuilder(up: up)) }
		        }
		        let __safeDI_windowSendableBuilder_plain = SafeDIMockScope_Window.Room_Scope.__safeDI_Builder<any Window>(back_yardBuilder: { _ in __safeDI_windowSendableBuilder.room_Sendable(SafeDISendableMockScope_Window.room_Sendable_Values()).back_yardBuilder(SafeDISendableMockScope_Window.Room_Scope.back_yardBuilder_Values()) })
		        let room: Room = __safeDI_room(up: __safeDI_windowSendableBuilder_plain, up_above: __safeDI_windowSendableBuilder.room_Sendable(SafeDISendableMockScope_Window.room_Sendable_Values()), safeDIOverrides: safeDIOverrides.room)
		        let room1: Room = __safeDI_room(up: __safeDI_windowSendableBuilder_plain, up_above: __safeDI_windowSendableBuilder.room1_Sendable(SafeDISendableMockScope_Window.room1_Sendable_Values()), safeDIOverrides: safeDIOverrides.room1)
		        return House(room: room, room1: room1)
		    }
		}

		extension House {
		    public enum __safeDI_House_mock_33F5912EDBCF87D2 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Room` is constructed within the public mock trees of module `Feature`.
		nonisolated public struct __safeDI_Feature_Room_MockConfiguration {
		    public init(
		        front: (@Sendable (@escaping () -> any Hall) -> Front)? = nil,
		        _ safeDIBuilder: ((Instantiator<Back>, SendableInstantiator<Front>) -> Room)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            front: front,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var front: (@Sendable (@escaping () -> any Hall) -> Front)? { __safeDI_storage.front }
		    /// Overrides how `Room` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Back>, SendableInstantiator<Front>) -> Room)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            front: (@Sendable (@escaping () -> any Hall) -> Front)?,
		            safeDIBuilder: ((Instantiator<Back>, SendableInstantiator<Front>) -> Room)?
		        ) {
		            self.front = front
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let front: (@Sendable (@escaping () -> any Hall) -> Front)?
		        let safeDIBuilder: ((Instantiator<Back>, SendableInstantiator<Front>) -> Room)?
		    }
		}

		extension Room {
		    static func __safeDI_init(back: Instantiator<Back>, front: SendableInstantiator<Front>, safeDIBuilder: ((Instantiator<Back>, SendableInstantiator<Front>) -> Room)?) -> Room {
		        if let safeDIBuilder { safeDIBuilder(back, front) } else { Room(back: back, front: front) }
		    }
		}
		#endif

		""")
	}

	/// Each member of the level that a room is handed is looked at once for it. `House`’s N rooms share a plain level, and
	/// `Room` has N plain builders beside `back`. The count is 7N²/2 + 89N/2 + 231, so it grows with the text and no faster.
	/// SafeDI 2.4.6 writes the whole tree of a `Room` for each of the rooms.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksAtEachMemberOncePerRoom_whenBuildersAndRoomsDoubleTogether() async throws {
		let steps = try await stepsAnsweringReads { Self.modules(isWindowRequired: false, isRoomOpenedByBuilder: true, reversed: false, nookCount: $0, roomCount: $0) }
		#expect(steps == [334, 465, 811, 1_839])
	}

	/// N houses, each with a public mock of its own that opens the one `Room` twice.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInProportionToThePublicMocks_whenTheyOpenOneRoom() async throws {
		let steps = try await stepsAnsweringReads { Self.modules(isWindowRequired: true, isRoomOpenedByBuilder: true, reversed: false, roomCount: 2, houseCount: $0) }
		#expect(steps == [669, 1_107, 1_983, 3_735])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsAnsweringReads(ofModules modules: (Int) -> [ModuleFixture]) async throws -> [Int] {
		var steps = [Int]()
		for count in [2, 4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules(count), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.filter { $0.step == .answeringReadsFromAbove }.reduce(0) { $0 + $1.elementCount })
		}
		return steps
	}

	/// The call of `House`’s mock with `builders`, the plain ones of which make a `PlainPane` and the others a `Pane`.
	private static func mock(passing builders: [String], overriding overrides: String? = nil) -> String {
		"House.mock(\((builders.map { "\($0): { \($0.contains("Sendable") ? "Pane" : "PlainPane")() }" } + (overrides.map { ["safeDIOverrides: \($0)"] } ?? [])).joined(separator: ", ")))"
	}

	private static func program(calling mock: String) -> String {
		"""
		func opened(_ room: Room) -> Room { room }
		func opened(_ builder: Instantiator<Room>) -> Room { builder.instantiate() }
		func opened(_ builder: SendableInstantiator<Room>) -> Room { builder.instantiate() }
		func porch(of room: Room) -> Porch { room.back.instantiate().yard as! Porch }
		func hallway(of room: Room) -> Hallway { room.front.instantiate().hall as! Hallway }
		func roomBehindFront(of room: Room) -> Room { opened(hallway(of: room).room) }
		let room = opened(\(mock).room)
		walk.show("the window behind the room’s back", porch(of: room).window as Any)
		walk.show("and behind that room’s", porch(of: opened(porch(of: room).room)).window as Any)
		walk.show("behind the back of the room behind its front", porch(of: roomBehindFront(of: room)).window as Any)
		walk.show("and of the room behind that one’s front", porch(of: roomBehindFront(of: roomBehindFront(of: room))).window as Any)
		walk.show("behind the back of a room behind back and front", porch(of: roomBehindFront(of: opened(porch(of: room).room))).window as Any)
		"""
	}

	/// - Parameter roomOfHouse: The type of the `room` that `House` declares.
	/// - Parameter hasLampOfRoom: Whether `Room` instantiates a `lamp` that `Pane` reads, and `App`’s `Root` has a mock that calls
	///   `House`’s.
	/// - Parameter nookCount: How many types with a `window` of their own `Room` opens through plain builders beside `Back`.
	private static func modules(isWindowRequired: Bool, isRoomOpenedByBuilder: Bool, roomOfHouse: String = "Room", hasWindowOfHallway: Bool = false, hasLampOfRoom: Bool = false, reversed: Bool, nookCount: Int = 0, roomCount: Int = 1, houseCount: Int = 0) -> [ModuleFixture] {
		func type(_ name: String, attribute: String = "", conformances: String = "", isInitializerPublic: Bool = true, _ declarations: [String]) -> String {
			let type = releasedValueType(named: name, attribute: attribute, conformances: conformances, declarations: reversed ? declarations.reversed() : declarations)
			return isInitializerPublic ? type : type.replacingOccurrences(of: "public init(", with: "init(")
		}
		let publicMock = "generateDependencyTree: true, generateMock: .public"
		let room = "@Instantiated public let room: \(isRoomOpenedByBuilder ? "Instantiator<Room>" : "Room")"
		let window = isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
		let nookBuilders = (0..<nookCount).map { "@Instantiated public let nook\($0): Instantiator<Nook\($0)>" }
		let laterRooms = (1..<roomCount).map { "@Instantiated public let room\($0): Room" }
		let feature = [
			"public protocol Window: AnyObject {}",
			type("Hallway", attribute: "fulfillingAdditionalTypes: [(any Hall).self]", conformances: ", Hall", (hasWindowOfHallway ? [window] : []) + [room]),
			type("Porch", attribute: "fulfillingAdditionalTypes: [(any Yard).self]", conformances: ", Yard", [window, room]),
			type("Room", (hasLampOfRoom ? ["@Instantiated public let lamp: Lamp"] : []) + ["@Instantiated public let back: Instantiator<Back>", "@Instantiated public let front: SendableInstantiator<Front>"] + nookBuilders),
			type("House", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let room: \(roomOfHouse)"] + laterRooms),
		] + (hasLampOfRoom ? [type("Lamp", [])] : []) + (0..<houseCount).map { type("House\($0)", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let room: Room"] + laterRooms) } + (0..<nookCount).map { type("Nook\($0)", [window]) }
		return [
			ModuleFixture(name: "Kit", packageName: "KitPackage", swiftFileContent: [
				"public protocol Hall: AnyObject {}",
				"public protocol Yard: AnyObject {}",
				type("Front", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let hall: any Hall"]),
				type("Back", attribute: publicMock, isInitializerPublic: false, ["@Instantiated public let yard: any Yard"]),
			]),
			ModuleFixture(name: "Feature", packageName: "FeaturePackage", swiftFileContent: feature.map { "import Kit\n\n\($0)" }, dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContent: [
				"import Feature\n\n" + type("Pane", attribute: "fulfillingAdditionalTypes: [(any Window).self]", conformances: ", Window", hasLampOfRoom ? ["@Received public let lamp: Lamp"] : []),
				"import Feature\n\n" + type("PlainPane", conformances: ", Window", []),
			] + (hasLampOfRoom ? ["import Feature\n\n" + type("Root", attribute: "isRoot: true, generateMock: true", ["@Instantiated public let house: House"])] : []), dependencies: ["Kit", "Feature"]),
		]
	}
}
