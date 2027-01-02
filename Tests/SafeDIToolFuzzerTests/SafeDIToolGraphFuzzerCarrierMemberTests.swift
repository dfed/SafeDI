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
@testable import SafeDIToolTestSupport

/// The `carrier.member` check: generated code stores or passes a seam's carrier, never a closure member of it apart
/// from it, but may call one under a name of its own (`GraphFuzzerCarrierMembers.membersReadApart(in:)`).
struct SafeDIToolGraphFuzzerCarrierMemberTests {
	@Test
	func membersReadApart_isEmpty_whenEveryMemberReadIsCalled() {
		let files = ["Feed/Home+SafeDI.swift": Self.home(body: """
		        let screen = __safeDI_apiBuilder.screen(__safeDI_Values1(theme: theme))
		        let api: any Api = screen.api()
		        self.init(theme: theme, api: api, screen: screen)
		"""), "Feed/Home+SafeDICarrier.swift": Self.carriers]

		#expect(GraphFuzzerCarrierMembers.membersReadApart(in: files) == [])
		#expect(GraphFuzzerCarrierMembers.judgedReadCount(in: files) == 2)
	}

	@Test
	func membersReadApart_isEmpty_whenMemberBoundWithLetIsOnlyCalled() {
		let files = ["Feed/Home+SafeDI.swift": Self.home(body: """
		        let screenMember = __safeDI_apiBuilder.screen
		        let screen = screenMember(__safeDI_Values1(theme: theme))
		        self.init(theme: theme, api: screen.api(), screen: screen)
		"""), "Feed/Home+SafeDICarrier.swift": Self.carriers]

		#expect(GraphFuzzerCarrierMembers.membersReadApart(in: files) == [])
		// The member itself, and the member of the level that calling it returns.
		#expect(GraphFuzzerCarrierMembers.judgedReadCount(in: files) == 2)
	}

	@Test
	func membersReadApart_reportsRead_whenMemberBoundWithLetIsPassedAsArgument() {
		let files = ["Feed/Home+SafeDI.swift": Self.home(body: """
		        let screenMember = __safeDI_apiBuilder.screen
		        self.init(theme: theme, screen: Self.build(screenMember))
		"""), "Feed/Home+SafeDICarrier.swift": Self.carriers]

		#expect(GraphFuzzerCarrierMembers.membersReadApart(in: files) == [
			"`Feed/Home+SafeDI.swift` line 4: `screenMember` is read apart from its carrier: self.init(theme: theme, screen: Self.build(screenMember))",
		])
	}

	@Test(arguments: [
		"let builder = Instantiator<Screen> { screenMember(values) }",
		"self.make = { screenMember(values) }",
		"@Sendable func build() -> Screen { screenMember(values) }",
		"self.kept = screenMember(values)",
		"self.make = { [screenMember] in screenMember(values) }",
		"let screen = try screenMember(values)",
		"func other(screenMember: Screen) { build(screenMember) }",
		"self.make = { let screenMember = 1; return build(screenMember) }",
	])
	func membersReadApart_isEmpty_whenMemberBoundWithLetIsOnlyCalled(inStatement statement: String) {
		#expect(Self.reads(in: "let screenMember = __safeDI_apiBuilder.screen\n\(statement)") == [])
	}

	/// Each statement stores, returns or passes the member, or gives it a second name.
	@Test(arguments: [
		"self.kept = screenMember",
		"return screenMember",
		"build(screenMember)",
		"self.kept = [screenMember]",
		"self.kept = (screenMember, 1)",
		"let other = screenMember",
		"self.make = { [kept = screenMember] in kept(values) }",
		"self.kept = { screenMember }",
		"self.kept = flag ? screenMember : other",
		"self.make = { let screenMember = 1; return screenMember }; build(screenMember)",
	])
	func membersReadApart_reportsReadOnce_whenMemberBoundWithLetIsUsedOtherwise(inStatement statement: String) {
		#expect(Self.reads(in: "let screenMember = __safeDI_apiBuilder.screen\n\(statement)") == ["screenMember"])
	}

	@Test
	func membersReadApart_reportsReadOfSecondFunctionOnly_whenTwoFunctionsBindMemberUnderOneName() {
		#expect(Self.reads(in: """
		func first() { let screenMember = __safeDI_apiBuilder.screen; build(screenMember(values)) }
		func second() { let screenMember = __safeDI_apiBuilder.screen; build(screenMember) }
		func third(screenMember: Screen) { build(screenMember) }
		""") == ["screenMember"])
	}

	@Test
	func membersReadApart_reportsRead_whenMemberIsBoundWithVar() {
		#expect(Self.reads(in: "var screenMember = __safeDI_apiBuilder.screen") == ["__safeDI_apiBuilder.screen"])
	}

	@Test
	func membersReadApart_reportsReadOfAnnotatedLet_whenItIsPassedAsArgument() {
		#expect(Self.reads(in: "let screenMember: (Values) -> __safeDI_ApiCarrier_Screen<any Api> = __safeDI_apiBuilder.screen; build(screenMember)") == ["screenMember"])
	}

	/// The way to the member leads through a call, a second name of the carrier, or a function that makes the carrier.
	@Test(arguments: [
		("build(__safeDI_apiBuilder.screen(values).api)", "__safeDI_apiBuilder.screen(values).api"),
		("let same = __safeDI_apiBuilder; build(same.screen)", "same.screen"),
		("func round(up: @escaping (Bool) -> __safeDI_ApiCarrier<any Api>) { build(up(true).screen) }", "up(true).screen"),
		("func round(up: Home.__safeDI_ApiCarrier<any Api>?) { build(up?.screen) }", "up?.screen"),
		("let make = { (up: __safeDI_ApiCarrier<any Api>) in build(up.screen) }", "up.screen"),
		("func round(up: __safeDI_ApiCarrier_Room<any Api>) { build(up.above.screen) }", "up.above.screen"),
	])
	func membersReadApart_reportsRead_whenWayToMemberIsLonger(body: String, read: String) {
		#expect(Self.reads(in: body) == [read])
	}

	/// A function declared in the initializer takes the member as a parameter that it only calls, or hands on to a function
	/// that does: itself, in a loop, or another one.
	@Test(arguments: [
		"func round(up: @escaping () -> Screen) -> Screen { Screen(above: up()) }",
		"func round(up: @escaping () -> Screen) -> Screen { Screen(again: Instantiator { round(up: up) }, above: up()) }",
		"func round(up above: @escaping () -> Screen) -> Screen { room(above: above) }; func room(above: @escaping () -> Screen) -> Screen { Screen(above: above()) }",
	])
	func membersReadApart_isEmpty_whenMemberIsHandedToFunctionThatOnlyCallsIt(functions: String) {
		#expect(Self.reads(in: "\(functions)\nself.screenBuilder = Instantiator { round(up: __safeDI_apiBuilder.screen) }") == [])
	}

	/// The function that takes the member stores it, returns it, or hands it to code that is not declared around the call.
	@Test(arguments: [
		"func round(up: @escaping () -> Screen) -> Screen { Screen(above: up) }",
		"func round(up: @escaping () -> Screen) -> () -> Screen { up }",
		"func round(up: @escaping () -> Screen) -> Screen { let above = up; return Screen(above: above()) }",
		"func round(up: @escaping () -> Screen) -> Screen { room(above: up) }; func room(above: @escaping () -> Screen) -> Screen { Screen(above: above) }",
		"func room() { func round(up: @escaping () -> Screen) -> Screen { up() } }",
	])
	func membersReadApart_reportsRead_whenMemberIsHandedToFunctionThatKeepsItOrIsNotInReach(functions: String) {
		#expect(Self.reads(in: "\(functions)\nself.screenBuilder = Instantiator { round(up: __safeDI_apiBuilder.screen) }") == ["__safeDI_apiBuilder.screen"])
	}

	/// A level's struct has the same name in every scope enum, so the enums around it tell which members it has.
	@Test(arguments: [
		("func round(up: Room_Scope.__safeDI_Builder<any Api>) { build(up.screen) }", ["up.screen"]),
		("func round(up: Shop.Home.Room_Scope.__safeDI_Builder<any Api>) { build(up.screen) }", ["up.screen"]),
		("func round(up: Room_Scope.__safeDI_Builder<any Api>) { let member = up.screen; build(member) }", ["member"]),
		("func round(up: Room_Scope.__safeDI_Builder<any Api>) { let member = up.screen; let second = member; build(second()) }", ["member"]),
		("func round(up: Room_Scope.__safeDI_Builder<any Api>) { build(up.screen().screen) }", ["up.screen().screen"]),
		("func round(up: Room_Scope.__safeDI_Builder<any Api>) { let member = up.screen; build(member()) }", []),
		("func round(up: Hall_Scope.__safeDI_Builder<any Api>) { build(up.screen) }", []),
		("func round(up: Hall_Scope.__safeDI_Builder<any Api>) { build(up.above.screen) }", ["up.above.screen"]),
	])
	func membersReadApart_reportsReadsOfClosureMembersOnly_whenCarrierIsLevelStruct(body: String, reads: [String]) {
		#expect(Self.reads(in: body, carriers: """
		extension Home {
		    nonisolated public enum Room_Scope {
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screen: () -> Room_Scope.__safeDI_Builder<__safeDI_Built>
		        }
		    }

		    nonisolated public enum Hall_Scope {
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let screen: Room_Scope.__safeDI_Builder<__safeDI_Built>
		            public let above: Room_Scope.__safeDI_Builder<__safeDI_Built>
		        }
		    }
		}
		""") == reads)
	}

	/// `Home` and `Shop` each declare a `Room_Scope`, and `Home` one more inside its `Hall_Scope`. `screen` is a closure of the
	/// level in `Home.Room_Scope` alone, and a carrier in the other two.
	@Test(arguments: [
		("Home", "Room_Scope", ["up.screen"]),
		("Shop", "Room_Scope", []),
		("Home", "Shop.Room_Scope", []),
		("Shop", "Home.Room_Scope", ["up.screen"]),
		("Home.Hall_Scope", "Room_Scope", []),
		("Home.Hall_Scope", "Home.Room_Scope", ["up.screen"]),
	])
	func membersReadApart_tellsLevelsOfOneNameApart_byTheTypesAroundThem(extendedType: String, scope: String, reads: [String]) {
		let files = [
			"Feed/Reader+SafeDI.swift": """
			extension \(extendedType) {
			    static func round(up: \(scope).__safeDI_Builder<any Api>) { build(up.screen) }
			}
			""",
			"Feed/Home+SafeDICarrier.swift": """
			extension Home {
			    nonisolated public enum Room_Scope {
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let screen: () -> Room_Scope.__safeDI_Builder<__safeDI_Built>
			        }
			    }

			    nonisolated public enum Hall_Scope {
			        nonisolated public enum Room_Scope {
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let screen: Home.Room_Scope.__safeDI_Builder<__safeDI_Built>
			            }
			        }
			    }
			}
			""",
			"Feed/Shop+SafeDICarrier.swift": """
			extension Shop {
			    nonisolated public enum Room_Scope {
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let screen: Home.Room_Scope.__safeDI_Builder<__safeDI_Built>
			        }
			    }
			}
			""",
		]

		#expect(GraphFuzzerCarrierMembers.membersReadApart(in: files).compactMap { $0.split(separator: "`").dropFirst(2).first.map(String.init) } == reads)
	}

	@Test
	func membersReadApart_reportsRead_whenMemberIsAssignedToProperty() {
		let files = ["Feed/Home+SafeDI.swift": Self.home(body: """
		        self.screenMember = __safeDI_apiBuilder.screen
		"""), "Feed/Home+SafeDICarrier.swift": Self.carriers]

		#expect(GraphFuzzerCarrierMembers.membersReadApart(in: files) == [
			"`Feed/Home+SafeDI.swift` line 3: `__safeDI_apiBuilder.screen` is read apart from its carrier: self.screenMember = __safeDI_apiBuilder.screen",
		])
	}

	@Test
	func membersReadApart_reportsRead_whenMemberOfCarrierAMemberReturnedIsPassedAsArgument() {
		let files = ["Feed/Home+SafeDI.swift": Self.home(body: """
		        let screen = __safeDI_apiBuilder.screen(__safeDI_Values1(theme: theme))
		        self.init(theme: theme, api: Self.build(screen.api), screen: screen)
		"""), "Feed/Home+SafeDICarrier.swift": Self.carriers]

		#expect(GraphFuzzerCarrierMembers.membersReadApart(in: files) == [
			"`Feed/Home+SafeDI.swift` line 4: `screen.api` is read apart from its carrier: self.init(theme: theme, api: Self.build(screen.api), screen: screen)",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func carrierMemberReadApartFailure_reportsFailure_whenAcceptedGraphPassesMemberApart() {
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: [])
		let outcome = GraphFuzzerToolOutcome.accepted(generatedFiles: ["Feed/Home+SafeDI.swift": Self.home(body: """
		        self.init(theme: theme, screen: Self.build(__safeDI_apiBuilder.screen))
		"""), "Feed/Home+SafeDICarrier.swift": Self.carriers], warnings: [])
		let runs = GraphFuzzerToolRuns(fixture: fixture, firstOutcome: outcome, secondOutcome: outcome)

		#expect(runs.carrierMemberReadApartFailure?.kind == .carrierMemberReadApart)
	}

	/// The expressions that the check reports in `body`, in source order.
	private static func reads(in body: String, carriers: String = carriers) -> [String] {
		GraphFuzzerCarrierMembers.membersReadApart(in: ["Feed/Home+SafeDI.swift": home(body: body), "Feed/Home+SafeDICarrier.swift": carriers])
			.compactMap { $0.split(separator: "`").dropFirst(2).first.map(String.init) }
	}

	/// A seam's initializer only generated code calls, taking the carrier of `Api`, around `body`.
	private static func home(body: String) -> String {
		"""
		extension Home {
		    public convenience init(__safeDI_theme theme: Theme, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		\(body)
		    }
		}
		"""
	}

	/// The carriers of `Home`'s hole type `Api`: the root's, whose member builds `Screen`'s level carrier, that level's, and one
	/// that holds the root's.
	private static let carriers = """
	extension Home {
	    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
	        public let screen: (__safeDI_Values1) -> __safeDI_ApiCarrier_Screen<__safeDI_Built>

	        public init(screen: @escaping (__safeDI_Values1) -> __safeDI_ApiCarrier_Screen<__safeDI_Built>) {
	            self.screen = screen
	        }
	    }

	    nonisolated public final class __safeDI_ApiCarrier_Room<__safeDI_Built> {
	        public let above: __safeDI_ApiCarrier<__safeDI_Built>
	    }

	    nonisolated public final class __safeDI_ApiCarrier_Screen<__safeDI_Built> {
	        public let api: () -> __safeDI_Built

	        public init(api: @escaping () -> __safeDI_Built) {
	            self.api = api
	        }
	    }
	}
	"""
}
