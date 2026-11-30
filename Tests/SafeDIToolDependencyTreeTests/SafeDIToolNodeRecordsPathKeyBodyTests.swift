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

/// A root whose tree keeps the path key’s body, each function declared in the body that builds its place, is laid out
/// from node records with that body: the layout that shares one function among alike places stops, and the records are
/// laid out again with every place keyed by its path (`TypeKeyBody.statements(ofRootBody:…keysEveryPlaceByItsPath:)`).
struct SafeDIToolNodeRecordsPathKeyBodyTests: ~Copyable {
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
	mutating func generate_nestsFunctionUnderEachParentAsItsTreeDoes_whenCloserLeavesNilALabelTheFunctionItCallsTakes() async throws {
		// `First` and `Second` each bind a `router` and build `Detail`, which receives it. `Mid`, built inside `Detail`, receives
		// `router` only if available as another type, so it is passed `nil`, and its closer has no `router` to pass a function
		// of `Detail` that took one: the tree declares `Detail`'s function under each parent, where it captures that parent's
		// `router`, and node records write the same body.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "Router", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let router: Router", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received let router: Router", "@Instantiated let midBuilder: Instantiator<Mid>"]),
				seamFixtureType(named: "Other", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Mid", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let router: Other?", "@Instantiated let detailBuilder: Instantiator<Detail>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_first() -> First {
		            let router = Router()
		            func __safeDI_detailBuilder() -> Detail {
		                func __safeDI_midBuilder() -> Mid {
		                    let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		                    return Mid(router: nil, detailBuilder: detailBuilder)
		                }
		                let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		                return Detail(router: router, midBuilder: midBuilder)
		            }
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return First(router: router, detailBuilder: detailBuilder)
		        }
		        let first: First = __safeDI_first()
		        func __safeDI_second() -> Second {
		            let router = Router()
		            func __safeDI_detailBuilder() -> Detail {
		                func __safeDI_midBuilder() -> Mid {
		                    let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		                    return Mid(router: nil, detailBuilder: detailBuilder)
		                }
		                let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		                return Detail(router: router, midBuilder: midBuilder)
		            }
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Second(router: router, detailBuilder: detailBuilder)
		        }
		        let second: Second = __safeDI_second()
		        self.init(first: first, second: second)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilInsideCycleAsItsTreeDoes_whenNearestDeclarationOfLabelCycleMemberReceivesIsAnotherType() async throws {
		// `Entry0` binds `mark: OtherMark` before it builds `ring0Builder`, whose `Ring0` receives `mark: Mark?` only if
		// available and is passed `nil`. `Ring1` closes the cycle on `Ring0`'s function, so it looks `mark` up too, and no call
		// of its function passes one.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let entry0: Entry0"]),
				seamFixtureType(named: "Entry0", isFinalClass: true, declarations: ["@Instantiated let mark: OtherMark", "@Instantiated let ring0Builder: Instantiator<Ring0>"]),
				seamFixtureType(named: "Ring0", isFinalClass: true, declarations: ["@Instantiated let ring1Builder: Instantiator<Ring1>", "@Received(onlyIfAvailable: true) let mark: Mark?"]),
				seamFixtureType(named: "Ring1", isFinalClass: true, declarations: ["@Instantiated let ring0Builder: Instantiator<Ring0>"]),
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: []),
				seamFixtureType(named: "OtherMark", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_entry0() -> Entry0 {
		            let mark = OtherMark()
		            func __safeDI_ring0Builder() -> Ring0 {
		                func __safeDI_ring1Builder() -> Ring1 {
		                    let ring0Builder = Instantiator<Ring0>(__safeDI_ring0Builder)
		                    return Ring1(ring0Builder: ring0Builder)
		                }
		                let ring1Builder = Instantiator<Ring1>(__safeDI_ring1Builder)
		                return Ring0(ring1Builder: ring1Builder, mark: nil)
		            }
		            let ring0Builder = Instantiator<Ring0>(__safeDI_ring0Builder)
		            return Entry0(mark: mark, ring0Builder: ring0Builder)
		        }
		        let entry0: Entry0 = __safeDI_entry0()
		        self.init(entry0: entry0)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLoopMemberInEachBodyThatBuildsItAsItsTreeDoes_whenWayBackToMemberRunsThroughCycleClosingCall() async throws {
		// `A` receives the root's `bBuilder`. `B` builds `C`, which builds `A` again, whose `bBuilder` is the one being built:
		// `A`'s function is called from the root's body and from `C`'s, and the tree declares it in each.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_bBuilder() -> B {
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            func __safeDI_cBuilder() -> C {
		                func __safeDI_aBuilder() -> A {
		                    A(bBuilder: bBuilder)
		                }
		                let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		                return C(aBuilder: aBuilder)
		            }
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return B(cBuilder: cBuilder)
		        }
		        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		        func __safeDI_aBuilder() -> A {
		            A(bBuilder: bBuilder)
		        }
		        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLoopMemberInEachBodyThatBuildsItAsItsTreeDoes_whenAnotherMemberDeclaresItsLabelAgain() async throws {
		// `A` declares its own `bBuilder`, which hides the root's from `A`'s tree. Its `B` receives `aBuilder`, the `A` being
		// built, so `B`'s function is called from the root's body and from `A`'s, and the tree declares it in each.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder() -> A {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            func __safeDI_bBuilder() -> B {
		                B(aBuilder: aBuilder)
		            }
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return A(bBuilder: bBuilder)
		        }
		        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		        func __safeDI_bBuilder() -> B {
		            B(aBuilder: aBuilder)
		        }
		        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		        self.init(aBuilder: aBuilder, bBuilder: bBuilder)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresFunctionPerFormRenameReadsAsItsTreeDoes_whenRenameOnlyIfAvailableIsBuiltBesideValueAndBeneathItsOptionalForm() async throws {
		// `Reader` renames `authToken` only if available, keeping the label. It is built under `Screen`, where `authToken` is
		// the root's `Secret`, and beneath `Detail`, whose own rename binds `authToken: Secret?`. The two places read other
		// types, so each has a function, as in the tree.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let authToken: Secret", "@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Secret", isFinalClass: true, declarations: [], conformances: ", Auth"),
				"public protocol Auth {}",
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let reader: Reader", "@Instantiated let left: Left"]),
				seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"token\", ofType: Secret.self, onlyIfAvailable: true) let authToken: Secret?", "@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"authToken\", ofType: Secret?.self, onlyIfAvailable: true) let authToken: (any Auth)?"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let authToken = Secret()
		        func __safeDI_reader() -> Reader {
		            let authToken: (any Auth)? = authToken // Declared as Reader.authToken
		            return Reader(authToken: authToken)
		        }
		        func __safeDI_left() -> Left {
		            let detail: Detail = __safeDI_detail()
		            return Left(detail: detail)
		        }
		        func __safeDI_detail() -> Detail {
		            let authToken: Secret? = nil // Declared as Detail.authToken
		            let reader: Reader = __safeDI_reader_(authToken: authToken)
		            return Detail(authToken: authToken, reader: reader)
		        }
		        func __safeDI_reader_(authToken: Secret?) -> Reader {
		            let authToken: (any Auth)? = authToken // Declared as Reader.authToken
		            return Reader(authToken: authToken)
		        }
		        func __safeDI_screen() -> Screen {
		            let reader: Reader = __safeDI_reader()
		            let left: Left = __safeDI_left()
		            return Screen(reader: reader, left: left)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(authToken: authToken, screen: screen)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}
