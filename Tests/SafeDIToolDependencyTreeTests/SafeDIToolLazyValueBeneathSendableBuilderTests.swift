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

/// Reads of a plain `LazilyInstantiated` with a property of a `Sendable` wrapper, such as a `SendableInstantiator`, on the
/// way from the declaration to the reader. Its `@Sendable` function cannot capture the plain wrapper, so the root is refused,
/// whoever else hands the reader the value itself or builds it with no `Sendable` wrapper on the way, and also where the read
/// is only if available. In a loop of types entered outside every `Sendable` wrapper SafeDI writes the capture and leaves it
/// to the compiler, which warns in the Swift 5 language mode and refuses it in Swift 6.
/// `SafeDIToolReadsFromAboveValueTests` builds each app again with either of the ways out, and apps with no `Sendable` wrapper
/// on the way.
struct SafeDIToolLazyValueBeneathSendableBuilderTests: ~Copyable {
	/// What Swift 5 says of the object that creates a value whose type isn’t `Sendable`; Swift 6 refuses its capture.
	private static let warningForValueThatIsNotSendable = "'init(_:)' is deprecated: a `Sendable` builder and other code share this lazy value, and its type isn’t `Sendable`. Make the type `Sendable`, or let no `Sendable` builder’s tree receive the value."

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

	@Test(arguments: LazyValueBeneathSendableBuilder.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsError_whenSendableFunctionWouldCaptureThePlainWrapperItsReaderReads(_ app: LazyValueBeneathSendableBuilder, reversesProperties: Bool) async {
		let fixture = UnrolledProductionTree("", app.lines, reversesProperties: reversesProperties).fixture
		await assertThrowsError(diagnostics: { app.diagnostics(in: fixture, at: $0["Root.swift"], reversesProperties: reversesProperties) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [fixture],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: LazyValueBeneathSendableBuilder.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenSendableFunctionWouldCaptureThePlainWrapperItsReaderReads(_ app: LazyValueBeneathSendableBuilder, reversesProperties: Bool) async {
		let fixture = UnrolledProductionTree("", app.lines, reversesProperties: reversesProperties).fixture.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(generateMock: true)")
		await assertThrowsError(diagnostics: { app.diagnostics(in: fixture, at: $0["Root.swift"], reversesProperties: reversesProperties) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [fixture],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_createsLazyValueInOneObject_whenLoopReadsTheValueOfATypeThatIsNotSendable() async throws {
		// `A`’s function is `@Sendable` only for the calls from `B`, so `Root` calls another of its functions, and both read the
		// one object that creates the value. That object is `Sendable` only if its value is, and `Analytics` is not, so the
		// compiler refuses this in Swift 6 and warns in Swift 5.
		let swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(analytics: LazilyInstantiated<Analytics>, aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let analytics: LazilyInstantiated<Analytics>
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Analytics: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(analytics: Analytics, bBuilder: SendableInstantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let analytics: Analytics
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: swiftFileContent,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_analytics() -> Analytics {
		            Analytics()
		        }
		        let __safeDI_shared_analytics = __safeDI_SharedLazyValue<Analytics>(__safeDI_analytics)
		        let analytics = LazilyInstantiated<Analytics> { __safeDI_shared_analytics.instance }
		        @Sendable nonisolated func __safeDI_bBuilder(analytics: __safeDI_SharedLazyValue<Analytics>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder_(analytics: analytics)
		            }
		            return B(aBuilder: aBuilder)
		        }
		        @Sendable nonisolated func __safeDI_aBuilder_(analytics: __safeDI_SharedLazyValue<Analytics>) -> A {
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(analytics: analytics)
		            }
		            return A(analytics: analytics.instance, bBuilder: bBuilder)
		        }
		        func __safeDI_aBuilder(analytics: __safeDI_SharedLazyValue<Analytics>) -> A {
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(analytics: analytics)
		            }
		            return A(analytics: analytics.instance, bBuilder: bBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(analytics: __safeDI_shared_analytics)
		        }
		        self.init(analytics: analytics, aBuilder: aBuilder)
		    }
		}
		"""])

		let warnings = try await warningsGeneratedCodeDrawsInSwift5(besideFixture: swiftFileContent, generatedFiles: output.generatedFiles ?? [:], filesToDelete: &filesToDelete)
		#expect(warnings == nil || warnings == [Self.warningForValueThatIsNotSendable], "Unexpected warnings \(warnings ?? [])")
	}

	@Test
	mutating func run_createsLazyValuesInOneObjectEach_whenLoopEnteredOutsideTheSendableBuilderReadsThem() async throws {
		// `Page` is built beneath the root’s wrappers and beneath `Hop`’s, each time by a plain builder, and builds `Fork` in a
		// `@Sendable` function. The values stay lazy, and one object creates each, whichever thread reads it first.
		let swiftFileContent = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let zed: LazilyInstantiated<Zed>", "@Instantiated let amber: LazilyInstantiated<Amber>", "@Instantiated let pageBuilder: Instantiator<Page>"]),
			seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Instantiated let forkBuilder: SendableInstantiator<Fork>"]),
			seamFixtureType(named: "Fork", isFinalClass: true, declarations: ["@Received let zed: Zed", "@Instantiated let side: Side", "@Instantiated let hopBuilder: Instantiator<Hop>"]),
			seamFixtureType(named: "Side", isFinalClass: true, declarations: ["@Received let amber: Amber"]),
			seamFixtureType(named: "Hop", isFinalClass: true, declarations: ["@Instantiated let zed: LazilyInstantiated<Zed>", "@Instantiated let amber: LazilyInstantiated<Amber>", "@Instantiated let pageBuilder: Instantiator<Page>"]),
			"""
			@Instantiable
			public struct Zed: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public struct Amber: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: swiftFileContent,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_zed() -> Zed {
		            Zed()
		        }
		        let __safeDI_shared_zed = __safeDI_SharedLazyValue<Zed>(__safeDI_zed)
		        let zed = LazilyInstantiated<Zed> { __safeDI_shared_zed.instance }
		        @Sendable nonisolated func __safeDI_amber() -> Amber {
		            Amber()
		        }
		        let __safeDI_shared_amber = __safeDI_SharedLazyValue<Amber>(__safeDI_amber)
		        let amber = LazilyInstantiated<Amber> { __safeDI_shared_amber.instance }
		        @Sendable nonisolated func __safeDI_forkBuilder(zed: __safeDI_SharedLazyValue<Zed>, amber: __safeDI_SharedLazyValue<Amber>) -> Fork {
		            let side = Side(amber: amber.instance)
		            let hopBuilder = Instantiator<Hop>(__safeDI_hopBuilder)
		            return Fork(zed: zed.instance, side: side, hopBuilder: hopBuilder)
		        }
		        @Sendable nonisolated func __safeDI_hopBuilder() -> Hop {
		            let __safeDI_shared_zed_ = __safeDI_SharedLazyValue<Zed>(__safeDI_zed_)
		            let zed = LazilyInstantiated<Zed> { __safeDI_shared_zed_.instance }
		            let __safeDI_shared_amber_ = __safeDI_SharedLazyValue<Amber>(__safeDI_amber_)
		            let amber = LazilyInstantiated<Amber> { __safeDI_shared_amber_.instance }
		            let pageBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder_(zed: __safeDI_shared_zed_, amber: __safeDI_shared_amber_)
		            }
		            return Hop(zed: zed, amber: amber, pageBuilder: pageBuilder)
		        }
		        @Sendable nonisolated func __safeDI_pageBuilder_(zed: __safeDI_SharedLazyValue<Zed>, amber: __safeDI_SharedLazyValue<Amber>) -> Page {
		            let forkBuilder = SendableInstantiator<Fork> {
		                __safeDI_forkBuilder(zed: zed, amber: amber)
		            }
		            return Page(forkBuilder: forkBuilder)
		        }
		        @Sendable nonisolated func __safeDI_zed_() -> Zed {
		            Zed()
		        }
		        @Sendable nonisolated func __safeDI_amber_() -> Amber {
		            Amber()
		        }
		        func __safeDI_pageBuilder(zed: __safeDI_SharedLazyValue<Zed>, amber: __safeDI_SharedLazyValue<Amber>) -> Page {
		            let forkBuilder = SendableInstantiator<Fork> {
		                __safeDI_forkBuilder(zed: zed, amber: amber)
		            }
		            return Page(forkBuilder: forkBuilder)
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(zed: __safeDI_shared_zed, amber: __safeDI_shared_amber)
		        }
		        self.init(zed: zed, amber: amber, pageBuilder: pageBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_createsLazyValueInOneObject_whenLoopMakesTheValueAgainInNoSendableWrapper() async throws {
		// `Porch` makes a `lamp` of its own for the next `Room`, and nothing in the app shows that `Lamp` is `Sendable`, which it is
		// not. The object that creates the value is `Sendable` only if the value is, so the compiler says so; it says nothing in
		// Swift 5 about a function that takes the instance.
		let swiftFileContent = [
			seamFixtureType(named: "Home", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let lamp: LazilyInstantiated<Lamp>", "@Instantiated let room: Room"]),
			seamFixtureType(named: "Room", isFinalClass: true, declarations: ["@Received let lamp: Lamp", "@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated let porchBuilder: Instantiator<Porch>"]),
			seamFixtureType(named: "Hall", isFinalClass: true, declarations: ["@Instantiated let roomBuilder: SendableInstantiator<Room>"]),
			seamFixtureType(named: "Porch", isFinalClass: true, declarations: ["@Instantiated let lamp: Lamp", "@Instantiated let roomBuilder: Instantiator<Room>"]),
			"""
			@Instantiable
			public final class Lamp: Instantiable {
			    public init() {}
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: swiftFileContent,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles == ["Home+SafeDI.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Home {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_lamp() -> Lamp {
		            Lamp()
		        }
		        let __safeDI_shared_lamp = __safeDI_SharedLazyValue<Lamp>(__safeDI_lamp)
		        let lamp = LazilyInstantiated<Lamp> { __safeDI_shared_lamp.instance }
		        func __safeDI_room(lamp: __safeDI_SharedLazyValue<Lamp>) -> Room {
		            let hallBuilder = Instantiator<Hall> {
		                __safeDI_hallBuilder(lamp: lamp)
		            }
		            let porchBuilder = Instantiator<Porch>(__safeDI_porchBuilder_)
		            return Room(lamp: lamp.instance, hallBuilder: hallBuilder, porchBuilder: porchBuilder)
		        }
		        func __safeDI_porchBuilder_() -> Porch {
		            let lamp = Lamp()
		            let roomBuilder = Instantiator<Room> {
		                __safeDI_room(lamp: __safeDI_SharedLazyValue<Lamp> { lamp })
		            }
		            return Porch(lamp: lamp, roomBuilder: roomBuilder)
		        }
		        func __safeDI_hallBuilder(lamp: __safeDI_SharedLazyValue<Lamp>) -> Hall {
		            let roomBuilder = SendableInstantiator<Room> {
		                __safeDI_roomBuilder(lamp: lamp)
		            }
		            return Hall(roomBuilder: roomBuilder)
		        }
		        @Sendable nonisolated func __safeDI_roomBuilder(lamp: __safeDI_SharedLazyValue<Lamp>) -> Room {
		            let hallBuilder = Instantiator<Hall> {
		                __safeDI_hallBuilder_(lamp: lamp)
		            }
		            let porchBuilder = Instantiator<Porch>(__safeDI_porchBuilder)
		            return Room(lamp: lamp.instance, hallBuilder: hallBuilder, porchBuilder: porchBuilder)
		        }
		        @Sendable nonisolated func __safeDI_hallBuilder_(lamp: __safeDI_SharedLazyValue<Lamp>) -> Hall {
		            let roomBuilder = SendableInstantiator<Room> {
		                __safeDI_roomBuilder(lamp: lamp)
		            }
		            return Hall(roomBuilder: roomBuilder)
		        }
		        @Sendable nonisolated func __safeDI_porchBuilder() -> Porch {
		            let lamp = Lamp()
		            let roomBuilder = Instantiator<Room> {
		                __safeDI_roomBuilder(lamp: __safeDI_SharedLazyValue<Lamp> { lamp })
		            }
		            return Porch(lamp: lamp, roomBuilder: roomBuilder)
		        }
		        let room: Room = __safeDI_room(lamp: __safeDI_shared_lamp)
		        self.init(lamp: lamp, room: room)
		    }
		}
		"""])

		let warnings = try await warningsGeneratedCodeDrawsInSwift5(besideFixture: swiftFileContent, generatedFiles: output.generatedFiles ?? [:], filesToDelete: &filesToDelete)
		#expect(warnings == nil || warnings == Array(repeating: Self.warningForValueThatIsNotSendable, count: 3), "Unexpected warnings \(warnings ?? [])")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}

/// An app in the lines of `UnrolledProductionTree` in which a `@Sendable` function would capture a plain wrapper.
struct LazyValueBeneathSendableBuilder: Sendable, CustomTestStringConvertible {
	/// One read that is refused, `label: type` on the last type of `chain`.
	struct Read {
		let label: String
		let type: String
		let chain: String
		/// The builder whose `@Sendable` function would capture the wrapper, and the type that declares it.
		let builder: String
		let builderOwner: String
		/// The types that declare the wrapper, the one the read finds first.
		let wrapperOwners: [String]

		var reader: Substring {
			chain.split(separator: " ").last ?? ""
		}
	}

	let name: String
	let lines: String
	let reads: [Read]

	var testDescription: String {
		name
	}

	/// Each app with each way to capture no plain wrapper: `Sendable` wrappers, and plain builders.
	static let capturingNoPlainWrapper = (declaringTheWrapper.map { ($0.name, $0.lines) } + capturedInLoops.map { ($0.name, $0.lines) }).flatMap { name, lines in
		[
			ReadsFromAboveShape("\(name)WithSendableWrappers", lines.replacingOccurrences(of: " LazilyInstantiated<", with: " SendableLazilyInstantiated<")),
			ReadsFromAboveShape("\(name)WithOtherBuilders", lines.replacingOccurrences(of: "SendableInstantiator<", with: "Instantiator<")),
		]
	}

	/// The diagnostics for `fixture`, which `path` holds: those of one reader follow the order it declares its reads in.
	func diagnostics(in fixture: String, at path: String, reversesProperties: Bool) -> String {
		let lines = fixture.components(separatedBy: "\n")
		func location(of property: String, on type: Substring) -> String {
			guard let declaration = lines.firstIndex(where: { $0.hasPrefix("public final class \(type):") }),
			      let line = lines[declaration...].firstIndex(where: { $0.hasSuffix(" let \(property)") })
			else { return "\(property) is not on \(type)" }
			return "\(path):\(line + 1):5"
		}
		let isOneReader = Set(reads.map(\.reader)).count == 1
		return (isOneReader && reversesProperties ? reads.reversed() : reads).map { read in
			let instance = read.type.hasSuffix("?") ? String(read.type.dropLast()) : read.type
			let wrapper = "LazilyInstantiated<\(instance)>"
			let owner = read.wrapperOwners[0]
			let declaringTypes = read.wrapperOwners.map { "`\($0)`" }.joined(separator: " and ")
			let remedy = if lines.contains(where: { $0.hasSuffix("@Forwarded let \(read.label): \(wrapper)") }) {
				"Declare `\(read.label)` on `\(owner)` as `@Forwarded let \(read.label): \(instance)` to fix. `\(instance)` must be `Sendable`."
			} else {
				"Declare `\(read.label)` on \(declaringTypes) as `Sendable\(wrapper)` to fix. A `SendableLazilyInstantiated` requires its instance type, `\(instance)`, to be `Sendable`."
			}
			return """
			\(location(of: "\(read.label): \(read.type)", on: read.reader)): error: @Received property `\(read.label): \(read.type)` cannot be received inside a `@Sendable` function in chain: \(read.chain). SafeDI builds `\(read.builder)` on `\(read.builderOwner)` in a `@Sendable` function, which cannot capture `\(read.label): \(wrapper)` on `\(owner)`, because `\(wrapper)` is not `Sendable`. \(remedy)
			\(location(of: "\(read.label): \(wrapper)", on: owner[...])): note: `\(read.label): \(wrapper)` is declared here
			"""
		}.joined(separator: "\n")
	}

	static let all = declaringTheWrapper + [
		// The wrapper is forwarded to the type that builds the reader, which the macro warns about: the way out is to forward the instance.
		LazyValueBeneathSendableBuilder(
			name: "Forwarded",
			lines: """
			Root = + pageBuilder: Instantiator<Page>
			Page = > amber: LazilyInstantiated<Amber>; + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber?", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Page"])],
		),
	]

	/// Loops of types a `@Sendable` function of which captures the wrapper: each compiles as it is in the Swift 5 language mode.
	static let capturedInLoops = [
		// Two wrappers of the loop: `Hop` declares `zed` again as one, and hands it to the next round.
		ReadsFromAboveShape("LoopDeclaresTheWrapperAgain", """
		Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = + leftBuilder: SendableInstantiator<Left>
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// `Middle`, which is in no loop, hands the root’s wrapper to the loop.
		ReadsFromAboveShape("LoopEnteredThroughAnotherType", """
		Root = + zed: LazilyInstantiated<Zed>; + middle: Middle
		Middle = + pageBuilder: Instantiator<Page>
		Page = + leftBuilder: SendableInstantiator<Left>
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// `Step` is built above `Hop`’s own `zed` and beneath it.
		ReadsFromAboveShape("LoopMemberBuiltTwice", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Fork = + hop: Hop; + reader: Reader; + step: Step
		Hop = + zed: Zed; + step: Step
		Reader = - amber: Amber
		Step = - zed: Zed; + amber: Amber; + pageBuilder: Instantiator<Page>
		Sendable Zed
		Sendable Amber
		"""),
		// Readers beside the loop, each built by a builder of its own.
		ReadsFromAboveShape("ReadersBesideTheLoop", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Fork = + hopBuilder: Instantiator<Hop>; + amberReaderBuilder: Instantiator<AmberReader>; + zedReaderBuilder: Instantiator<ZedReader>
		Hop = + zed: Zed; + amber: Amber; + tailBuilder: Instantiator<Tail>
		Tail = - zed: Zed; + pageBuilder: Instantiator<Page>
		AmberReader = - amber: Amber
		ZedReader = - zed: Zed
		Sendable Zed
		Sendable Amber
		"""),
		// A loop that branches: `Left` and `Right` read a value each and both build `Hop`, which holds wrappers of its own.
		ReadsFromAboveShape("BranchingLoop", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Fork = + left: Left; + right: Right
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Right = - amber: Amber; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		Sendable Amber
		"""),
		// `Left` is in the loop and `Side` is not.
		ReadsFromAboveShape("LoopAndSide", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Fork = + left: Left; + side: Side
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Side = - amber: Amber
		Hop = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		Sendable Amber
		"""),
		// The loop above, and one that has nothing to do with it under the same root.
		ReadsFromAboveShape("LoopAndSideBesideAnotherLoop", """
		Root = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>; + ringBuilder: Instantiator<Ring>
		Page = + forkBuilder: SendableInstantiator<Fork>
		Fork = + left: Left; + side: Side
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Side = - amber: Amber
		Hop = + zed: LazilyInstantiated<Zed>; + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Ring = + bandBuilder: SendableInstantiator<Band>
		Band = + ringBuilder: Instantiator<Ring>
		Sendable Zed
		Sendable Amber
		"""),
		// Nothing above `Other` provides `zed`, so `Page` takes it as an optional.
		ReadsFromAboveShape("LoopReadsOnlyIfAvailable", """
		Root = + main: Main; + other: Other
		Main = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Other = + pageBuilder: Instantiator<Page>
		Page = + leftBuilder: SendableInstantiator<Left>
		Left = -? zed: Zed; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// `Hop` builds the way back into the loop when `middle` is first read.
		ReadsFromAboveShape("LazyPropertyClosesTheLoop", """
		Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = + leftBuilder: SendableInstantiator<Left>
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Hop = + zed: LazilyInstantiated<Zed>; + middle: LazilyInstantiated<Middle>
		Sendable Middle = + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// `Hop` declares `zed` again in a wrapper that is `Sendable`.
		ReadsFromAboveShape("SendableWrapperInTheLoop", """
		Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = + leftBuilder: SendableInstantiator<Left>
		Left = - zed: Zed; + hopBuilder: Instantiator<Hop>
		Hop = + zed: SendableLazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// A loop reached both with a `Sendable` builder and without one, which declares nothing again.
		ReadsFromAboveShape("LoopReachedWithAndWithoutSendableBuilder", """
		Root = + amber: LazilyInstantiated<Amber>; + pageBuilder: Instantiator<Page>
		Page = + reader: Reader; + readerBuilder: SendableInstantiator<Reader>
		Reader = - amber: Amber; + pageBuilder: Instantiator<Page>
		Sendable Amber
		"""),
		// A loop without a `Sendable` builder: only `Side`, which is not in it, is built by one.
		ReadsFromAboveShape("SendableBuilderOutOfTheLoop", """
		Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = + sideBuilder: SendableInstantiator<Side>; + hopBuilder: Instantiator<Hop>
		Side = - zed: Zed
		Hop = + pageBuilder: Instantiator<Page>
		Sendable Zed
		"""),
		// A loop of one type, which builds itself again.
		ReadsFromAboveShape("LoopOfOneType", """
		Root = + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = - zed: Zed; + pageBuilder: SendableInstantiator<Page>
		Sendable Zed
		"""),
		// A loop whose member reads two values only if available.
		ReadsFromAboveShape("LoopOnlyIfAvailable", """
		Root = + amber: LazilyInstantiated<Amber>; + zed: LazilyInstantiated<Zed>; + pageBuilder: Instantiator<Page>
		Page = + readerBuilder: SendableInstantiator<Reader>
		Reader = -? amber: Amber; -? zed: Zed; + pageBuilder: Instantiator<Page>
		Sendable Amber
		Sendable Zed
		"""),
	]

	/// The apps whose wrapper a type instantiates, which build with either way out.
	static let declaringTheWrapper = [
		// No loop: `Left` holds the wrappers, `Right` the values themselves, and both build `Page`.
		LazyValueBeneathSendableBuilder(
			name: "AnotherCallerHoldsTheValue",
			lines: """
			Root = + left: Left; + right: Right
			Left = + amber: LazilyInstantiated<Amber>; + zed: LazilyInstantiated<Zed>; + page: Page
			Right = + amber: Amber; + zed: Zed; + page: Page
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber; - zed: Zed
			Sendable Amber
			Sendable Zed
			""",
			reads: ["Amber", "Zed"].map { Read(label: $0.lowercased(), type: $0, chain: "Root -> Left -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Left"]) },
		),
		LazyValueBeneathSendableBuilder(
			name: "OnlyIfAvailable",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + page: Page
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber?", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
		LazyValueBeneathSendableBuilder(
			name: "OnlyIfAvailableAndAnotherCallerHoldsTheValue",
			lines: """
			Root = + left: Left; + right: Right
			Left = + amber: LazilyInstantiated<Amber>; + page: Page
			Right = + amber: Amber; + page: Page
			Page = + readerBuilder: SendableInstantiator<Reader>
			Reader = -? amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber?", chain: "Root -> Left -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Left"])],
		),
		// `Page` receives the instance too, outside the builder. A plain receive declares nothing: it passes the wrapper on.
		LazyValueBeneathSendableBuilder(
			name: "ReceivedOutsideSendableBuilderToo",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + page: Page
			Page = - amber: Amber; + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
		// `Room`, which receives the instance too, enters a loop inside `roomBuilder`’s function. `Hall` holds `amber` again in a
		// `Sendable` wrapper, so the loop’s functions take the instance.
		LazyValueBeneathSendableBuilder(
			name: "LoopThatMakesTheValueAgainInsideSendableBuilder",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + den: Den
			Den = - amber: Amber; + roomBuilder: SendableInstantiator<Room>
			Room = - amber: Amber; + hallBuilder: Instantiator<Hall>
			Hall = + amber: SendableLazilyInstantiated<Amber>; + roomBuilder: SendableInstantiator<Room>
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber", chain: "Root -> Den -> Room", builder: "roomBuilder: SendableInstantiator<Room>", builderOwner: "Den", wrapperOwners: ["Root"])],
		),
		// `Page` builds `Reader` itself too, with no `Sendable` wrapper on the way: one way that has one is enough.
		LazyValueBeneathSendableBuilder(
			name: "ReachedWithAndWithoutSendableBuilder",
			lines: """
			Root = + amber: LazilyInstantiated<Amber>; + page: Page
			Page = + reader: Reader; + readerBuilder: SendableInstantiator<Reader>
			Reader = - amber: Amber
			Sendable Amber
			""",
			reads: [Read(label: "amber", type: "Amber", chain: "Root -> Page -> Reader", builder: "readerBuilder: SendableInstantiator<Reader>", builderOwner: "Page", wrapperOwners: ["Root"])],
		),
	]
}
