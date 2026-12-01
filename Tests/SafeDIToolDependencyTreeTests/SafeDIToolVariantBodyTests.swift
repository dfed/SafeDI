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

/// The functions a production root on a cycle is laid out with.
struct SafeDIToolVariantBodyTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToReceiveOfBuilderStillBeingBuilt_whenScreensOpenEachOther() async throws {
		// `Detail` receives `detail` only if available while it is the `detail` being built, so it is passed `nil`; no
		// other receive is. `Root` is laid out from node records, so the root's whole text is what this pins.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let logger: Logger
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(logger: Logger, screenBuilder: Instantiator<Screen>) { self.logger = logger; self.screenBuilder = screenBuilder }
				}

				@Instantiable public final class Logger: Instantiable {
				    public init() {}
				}

				@Instantiable public final class Screen: Instantiable {
				    @Received(onlyIfAvailable: true) let logger: Logger?
				    @Instantiated let detail: Detail
				    @Instantiated let nextBuilder: Instantiator<Next>
				    public init(logger: Logger?, detail: Detail, nextBuilder: Instantiator<Next>) { self.logger = logger; self.detail = detail; self.nextBuilder = nextBuilder }
				}

				@Instantiable public final class Detail: Instantiable {
				    @Received(onlyIfAvailable: true) let detail: Detail?
				    public init(detail: Detail?) { self.detail = detail }
				}

				@Instantiable public final class Next: Instantiable {
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let logger = Logger()
		        func __safeDI_screenBuilder() -> Screen {
		            let detail = Detail(detail: nil)
		            let nextBuilder = Instantiator<Next>(__safeDI_nextBuilder)
		            return Screen(logger: logger, detail: detail, nextBuilder: nextBuilder)
		        }
		        func __safeDI_nextBuilder() -> Next {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Next(screenBuilder: screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        self.init(logger: logger, screenBuilder: screenBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsOneBodyPerTypeOnCycle_whenEveryCallOfTypeIsAnsweredAlike() async throws {
		// `Screen` and `Next` open each other. Node records accept `Root`'s world, so it is laid out from them before any
		// plan is made: one function for `screenBuilder` and one for `nextBuilder`, the call of `screenBuilder` inside
		// `nextBuilder` closing the cycle on the first, as `Root`'s call is answered alike (`logger` by `Root`, and
		// `screenBuilder` being built).
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let logger: Logger
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(logger: Logger, screenBuilder: Instantiator<Screen>) { self.logger = logger; self.screenBuilder = screenBuilder }
					}

					@Instantiable public final class Logger: Instantiable { public init() {} }

					@Instantiable public final class Screen: Instantiable {
					    @Received let logger: Logger
					    @Instantiated let nextBuilder: Instantiator<Next>
					    public init(logger: Logger, nextBuilder: Instantiator<Next>) { self.logger = logger; self.nextBuilder = nextBuilder }
					}

					@Instantiable public final class Next: Instantiable {
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		reportContinuation.finish()
		var rootsLaidOutFromNodeRecords = [String]()
		for await report in reportStream where report.isLaidOutFromNodeRecords {
			rootsLaidOutFromNodeRecords.append(report.root)
		}

		#expect(rootsLaidOutFromNodeRecords == ["Root"])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        let logger = Logger()
		        func __safeDI_screenBuilder() -> Screen {
		            let nextBuilder = Instantiator<Next>(__safeDI_nextBuilder)
		            return Screen(logger: logger, nextBuilder: nextBuilder)
		        }
		        func __safeDI_nextBuilder() -> Next {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Next(screenBuilder: screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        self.init(logger: logger, screenBuilder: screenBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesOneFunctionPerScreen_whenScreensOpenEachOtherBeneathTypeOnNoCycle() async throws {
		// `Shell` is on no cycle, so `Root` builds it and calls `screenBuilder` two scopes down. `Screen` and `Next` open
		// each other, so each has one function. `Screen`'s tree reads `logger` through `Root`'s `LazilyInstantiated`,
		// `clock` from `Root`, and `theme`, which nothing declares. `Root` is laid out from node records, so the root's
		// whole text is what this pins.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true) public final class Root: Instantiable {
				    @Instantiated let logger: LazilyInstantiated<Logger>
				    @Instantiated let clock: Clock
				    @Instantiated let shell: Shell
				    public init(logger: LazilyInstantiated<Logger>, clock: Clock, shell: Shell) { self.logger = logger; self.clock = clock; self.shell = shell }
				}

				@Instantiable public final class Logger: Instantiable { public init() {} }

				@Instantiable public final class Clock: Instantiable { public init() {} }

				public final class Theme {}

				@Instantiable public final class Shell: Instantiable {
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				}

				@Instantiable public final class Screen: Instantiable {
				    @Received let logger: Logger
				    @Received let clock: Clock
				    @Received(onlyIfAvailable: true) let theme: Theme?
				    @Instantiated let nextBuilder: Instantiator<Next>
				    public init(logger: Logger, clock: Clock, theme: Theme?, nextBuilder: Instantiator<Next>) { self.logger = logger; self.clock = clock; self.theme = theme; self.nextBuilder = nextBuilder }
				}

				@Instantiable public final class Next: Instantiable {
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_logger() -> Logger {
		            Logger()
		        }
		        let logger = LazilyInstantiated<Logger>(__safeDI_logger)
		        let clock = Clock()
		        func __safeDI_screenBuilder() -> Screen {
		            let nextBuilder = Instantiator<Next>(__safeDI_nextBuilder)
		            return Screen(logger: logger.instance, clock: clock, theme: nil, nextBuilder: nextBuilder)
		        }
		        func __safeDI_nextBuilder() -> Next {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Next(screenBuilder: screenBuilder)
		        }
		        func __safeDI_shell() -> Shell {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Shell(screenBuilder: screenBuilder)
		        }
		        let shell: Shell = __safeDI_shell()
		        self.init(logger: logger, clock: clock, shell: shell)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesOneFunctionPerTypeOnCycle_whenEachMemberDeclaresLabelHubReceivesOnlyIfAvailable() async throws {
		// A hub opens 8 members, each of which declares its own label and opens the hub again, and the hub's leaf receives
		// every member's label only if available. A path around the cycle can declare any subset of the labels, so a
		// function per set of answers would be 2^8 hubs and 8·2^7 members. The root writes one function per type, which
		// takes each label as an optional parameter: 9 functions. `Root` is laid out from node records, so the root's
		// whole text is what this pins.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.hubOpeningMembers(count: 8),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hubBuilder(label1: Label1?, label2: Label2?, label3: Label3?, label4: Label4?, label5: Label5?, label6: Label6?, label7: Label7?, label0: Label0?) -> Hub {
		            let member0Builder = Instantiator<Member0> {
		                __safeDI_member0Builder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7)
		            }
		            let member1Builder = Instantiator<Member1> {
		                __safeDI_member1Builder(label0: label0, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7)
		            }
		            let member2Builder = Instantiator<Member2> {
		                __safeDI_member2Builder(label0: label0, label1: label1, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7)
		            }
		            let member3Builder = Instantiator<Member3> {
		                __safeDI_member3Builder(label0: label0, label1: label1, label2: label2, label4: label4, label5: label5, label6: label6, label7: label7)
		            }
		            let member4Builder = Instantiator<Member4> {
		                __safeDI_member4Builder(label0: label0, label1: label1, label2: label2, label3: label3, label5: label5, label6: label6, label7: label7)
		            }
		            let member5Builder = Instantiator<Member5> {
		                __safeDI_member5Builder(label0: label0, label1: label1, label2: label2, label3: label3, label4: label4, label6: label6, label7: label7)
		            }
		            let member6Builder = Instantiator<Member6> {
		                __safeDI_member6Builder(label0: label0, label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label7: label7)
		            }
		            let member7Builder = Instantiator<Member7> {
		                __safeDI_member7Builder(label0: label0, label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6)
		            }
		            let leaf = Leaf(label0: label0, label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7)
		            return Hub(member0Builder: member0Builder, member1Builder: member1Builder, member2Builder: member2Builder, member3Builder: member3Builder, member4Builder: member4Builder, member5Builder: member5Builder, member6Builder: member6Builder, member7Builder: member7Builder, leaf: leaf)
		        }
		        func __safeDI_member0Builder(label1: Label1?, label2: Label2?, label3: Label3?, label4: Label4?, label5: Label5?, label6: Label6?, label7: Label7?) -> Member0 {
		            let label0 = Label0()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member0(label0: label0, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member1Builder(label0: Label0?, label2: Label2?, label3: Label3?, label4: Label4?, label5: Label5?, label6: Label6?, label7: Label7?) -> Member1 {
		            let label1 = Label1()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member1(label1: label1, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member2Builder(label0: Label0?, label1: Label1?, label3: Label3?, label4: Label4?, label5: Label5?, label6: Label6?, label7: Label7?) -> Member2 {
		            let label2 = Label2()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member2(label2: label2, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member3Builder(label0: Label0?, label1: Label1?, label2: Label2?, label4: Label4?, label5: Label5?, label6: Label6?, label7: Label7?) -> Member3 {
		            let label3 = Label3()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member3(label3: label3, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member4Builder(label0: Label0?, label1: Label1?, label2: Label2?, label3: Label3?, label5: Label5?, label6: Label6?, label7: Label7?) -> Member4 {
		            let label4 = Label4()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member4(label4: label4, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member5Builder(label0: Label0?, label1: Label1?, label2: Label2?, label3: Label3?, label4: Label4?, label6: Label6?, label7: Label7?) -> Member5 {
		            let label5 = Label5()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member5(label5: label5, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member6Builder(label0: Label0?, label1: Label1?, label2: Label2?, label3: Label3?, label4: Label4?, label5: Label5?, label7: Label7?) -> Member6 {
		            let label6 = Label6()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member6(label6: label6, hubBuilder: hubBuilder)
		        }
		        func __safeDI_member7Builder(label0: Label0?, label1: Label1?, label2: Label2?, label3: Label3?, label4: Label4?, label5: Label5?, label6: Label6?) -> Member7 {
		            let label7 = Label7()
		            let hubBuilder = Instantiator<Hub> {
		                __safeDI_hubBuilder(label1: label1, label2: label2, label3: label3, label4: label4, label5: label5, label6: label6, label7: label7, label0: label0)
		            }
		            return Member7(label7: label7, hubBuilder: hubBuilder)
		        }
		        let hubBuilder = Instantiator<Hub> {
		            __safeDI_hubBuilder(label1: nil, label2: nil, label3: nil, label4: nil, label5: nil, label6: nil, label7: nil, label0: nil)
		        }
		        self.init(hubBuilder: hubBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTreeWritesIt_whenCycleFunctionTakesByValueLabelsItsMembersDeclareLazily() async throws {
		// Each of the hub's members declares its label lazily, and the leaf in the hub's body receives each only if
		// available. The facts take each label as an optional wrapper whose instance the leaf reads; today's function
		// takes the value: the records take the value too, and the leaf reads its enclosing function's parameter, not the
		// wrapper its own key names.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.hubOpeningMembers(count: 3, declaringLabelsLazily: true),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	// MARK: Private

	/// A root that opens a hub, which opens `count` members and builds a leaf that receives each member's label only if
	/// available; each member declares its own label, lazily where `declaringLabelsLazily`, and opens the hub again.
	private static func hubOpeningMembers(count: Int, declaringLabelsLazily: Bool = false) -> [String] {
		var files = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let hubBuilder: Instantiator<Hub>"]),
			seamFixtureType(named: "Hub", isFinalClass: true, declarations: (0..<count).map { "@Instantiated let member\($0)Builder: Instantiator<Member\($0)>" } + ["@Instantiated let leaf: Leaf"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: (0..<count).map { "@Received(onlyIfAvailable: true) let label\($0): Label\($0)?" }),
		]
		for member in 0..<count {
			let label = declaringLabelsLazily ? "LazilyInstantiated<Label\(member)>" : "Label\(member)"
			files.append(seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Instantiated let label\(member): \(label)", "@Instantiated let hubBuilder: Instantiator<Hub>"]))
			files.append(seamFixtureType(named: "Label\(member)", isFinalClass: true, declarations: []))
		}
		return files
	}

	private var filesToDelete: [URL]
}
