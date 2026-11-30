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

/// Node records of a rename (`NodeRecords.renameClaim(of:in:)`): each place declares the rename as the tree's place does,
/// bound from its fulfilling property, or, only if available, to `nil` where nothing it reads is available.
struct SafeDIToolNodeRecordsRenameTests: ~Copyable {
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
	mutating func generate_laysOutRootFromNodeRecords_whenTypeRenamesRequiredProperty() async throws {
		// `Profile` receives `user` as `account`, which its sibling `user` provides.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(user: User, profile: Profile) {
				        self.user = user
				        self.profile = profile
				    }
				    @Instantiated let user: User
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public final class Profile: Instantiable {
				    public init(account: User) {
				        self.account = account
				    }
				    @Received(fulfilledByDependencyNamed: "user", ofType: User.self) let account: User
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        let user = User()
		        func __safeDI_profile() -> Profile {
		            let account: User = user // Declared as Profile.account
		            return Profile(account: account)
		        }
		        let profile: Profile = __safeDI_profile()
		        self.init(user: user, profile: profile)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRenameOnlyIfAvailableFindsNothing() async throws {
		// Nothing above `Profile` declares `theme`, so its rename `style` is `nil`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(profile: Profile) {
				        self.profile = profile
				    }
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public final class Profile: Instantiable {
				    public init(style: Theme?) {
				        self.style = style
				    }
				    @Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self, onlyIfAvailable: true) let style: Theme?
				}
				""",
				"""
				public struct Theme {}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_profile() -> Profile {
		            let style: Theme? = nil // Declared as Profile.style
		            return Profile(style: style)
		        }
		        let profile: Profile = __safeDI_profile()
		        self.init(profile: profile)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRenameOnlyIfAvailableReadsForwardedOptional() async throws {
		// `Profile` renames `theme` only if available, which `Screen` forwards optional, so the rename reads an optional.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public final class Screen: Instantiable {
				    public init(theme: Theme?, profile: Profile) {
				        self.theme = theme
				        self.profile = profile
				    }
				    @Forwarded let theme: Theme?
				    @Instantiated let profile: Profile
				}
				""",
				"""
				@Instantiable
				public final class Profile: Instantiable {
				    public init(style: Theme?) {
				        self.style = style
				    }
				    @Received(fulfilledByDependencyNamed: "theme", ofType: Theme.self, onlyIfAvailable: true) let style: Theme?
				}
				""",
				"""
				public struct Theme {}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_profile(theme: Theme?) -> Profile {
		            let style: Theme? = theme // Declared as Profile.style
		            return Profile(style: style)
		        }
		        func __safeDI_screenBuilder(theme: Theme?) -> Screen {
		            let profile: Profile = __safeDI_profile(theme: theme)
		            return Screen(theme: theme, profile: profile)
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(theme: $0)
		        }
		        self.init(screenBuilder: screenBuilder)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRootAsTheTreeWritesIt_whenTwoPathsHandARenamesLabelOneAsAnOptionalDeferredParametersInstance() async throws {
		// `Reader` keeps `authToken`'s label under a rename and is built under `Screen` directly, where `authToken` is the
		// instance of the memo of the seam's optional deferred parameter, and beneath `Detail`'s rename, whose value is no
		// wrapper's: the tree binds `Reader`'s rename two ways. The seam's root's keys are seeded from its parameters, so the
		// two calls key `Reader` apart, a variant each, and the one that reads the memo's instance through an optional
		// binding reads it as the tree does: the answers mark the root's parameter as held in the memo.
		let fixtureFiles = Self.labelKeepingRenameFixtureFiles
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let authToken = Secret()
			        func __safeDI_screen() -> Screen {
			            _ = Screen.__safeDI_Screen_E9BA667A7B6A8A1B.self
			            return Screen(__safeDI_authToken: authToken, __safeDI_token: nil)
			        }
			        let screen: Screen = __safeDI_screen()
			        self.init(authToken: authToken, screen: screen)
			    }
			}
			""",
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_authToken __safeDI_authToken_: @autoclosure @escaping () -> Secret?, __safeDI_token: @autoclosure @escaping () -> Secret?) {
			        let authToken = LazilyInstantiated<Secret?>(__safeDI_authToken_)
			        let token = LazilyInstantiated<Secret?>(__safeDI_token)
			        @inline(never) func __safeDI_reader() -> Reader {
			            let authToken: (any Auth)? = authToken.instance // Declared as Reader.authToken
			            return Reader(authToken: authToken)
			        }
			        let reader: Reader = __safeDI_reader()
			        @inline(never) func __safeDI_detail() -> Detail {
			            let authToken: Secret? = token.instance // Declared as Detail.authToken
			            let reader: Reader = __safeDI_reader_(authToken: authToken)
			            return Detail(authToken: authToken, reader: reader)
			        }
			        @inline(never) func __safeDI_reader_(authToken: Secret?) -> Reader {
			            let authToken: (any Auth)? = authToken // Declared as Reader.authToken
			            return Reader(authToken: authToken)
			        }
			        @inline(never) func __safeDI_left() -> Left {
			            let detail: Detail = __safeDI_detail()
			            return Left(detail: detail)
			        }
			        let left: Left = __safeDI_left()
			        self.init(reader: reader, left: left)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_E9BA667A7B6A8A1B {}
			}
			""",
		])
		// Each `Reader` is handed the value the same types built in one module, with no seam, hand it.
		let inlineFiles = fixtureFiles.mapValues { inlineFixture([$0])[0] }
		let inlineOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: inlineFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: inlineFiles, generatedFiles: inlineOutput.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeRenamesBuilderOnlyIfAvailableThatNoSiblingBuilds() async throws {
		// `Detail` receives `tokenBuilder` as `authTokenBuilder` only if available, and builds no `tokenBuilder` of its own:
		// a rename no loop of builders can hold, bound from its fulfilling property as a rename of a value is.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init(tokenBuilder: Instantiator<Token>, detail: Detail) {
				        self.tokenBuilder = tokenBuilder
				        self.detail = detail
				    }
				    @Instantiated let tokenBuilder: Instantiator<Token>
				    @Instantiated let detail: Detail
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
				    public init(authTokenBuilder: Instantiator<Token>?) {
				        self.authTokenBuilder = authTokenBuilder
				    }
				    @Received(fulfilledByDependencyNamed: "tokenBuilder", ofType: Instantiator<Token>.self, onlyIfAvailable: true) let authTokenBuilder: Instantiator<Token>?
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_tokenBuilder() -> Token {
		            Token()
		        }
		        let tokenBuilder = Instantiator<Token>(__safeDI_tokenBuilder)
		        func __safeDI_detail() -> Detail {
		            let authTokenBuilder: Instantiator<Token>? = tokenBuilder // Declared as Detail.authTokenBuilder
		            return Detail(authTokenBuilder: authTokenBuilder)
		        }
		        let detail: Detail = __safeDI_detail()
		        self.init(tokenBuilder: tokenBuilder, detail: detail)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheTreesValues_whenSeamsOwnRootHandsALabelKeepingRenameItsRead() async throws {
		// Approved difference 52: `Reader` beneath `Detail`'s rename is declared at the seam's own root and handed
		// `authToken`, where the tree nests it in `Detail`'s function. Both texts build the same values in the same order.
		try await expectTreesValues(fixtureFiles: Self.labelKeepingRenameFixtureFiles, treeFiles: [
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_authToken __safeDI_authToken_: @autoclosure @escaping () -> Secret?, __safeDI_token: @autoclosure @escaping () -> Secret?) {
			        let authToken = LazilyInstantiated<Secret?>(__safeDI_authToken_)
			        let token = LazilyInstantiated<Secret?>(__safeDI_token)
			        @inline(never) func __safeDI_reader() -> Reader {
			            let authToken: (any Auth)? = authToken.instance // Declared as Reader.authToken
			            return Reader(authToken: authToken)
			        }
			        let reader: Reader = __safeDI_reader()
			        @inline(never) func __safeDI_left() -> Left {
			            @inline(never) func __safeDI_detail() -> Detail {
			                let authToken: Secret? = token.instance // Declared as Detail.authToken
			                @inline(never) func __safeDI_reader() -> Reader {
			                    let authToken: (any Auth)? = authToken // Declared as Reader.authToken
			                    return Reader(authToken: authToken)
			                }
			                let reader: Reader = __safeDI_reader()
			                return Detail(authToken: authToken, reader: reader)
			            }
			            let detail: Detail = __safeDI_detail()
			            return Left(detail: detail)
			        }
			        let left: Left = __safeDI_left()
			        self.init(reader: reader, left: left)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_E9BA667A7B6A8A1B {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheTreesValues_whenSeamsOwnRootHandsALabelKeepingRenameOfARenameItsRead() async throws {
		// Approved difference 52: `Sub` keeps the label of `Detail`'s rename of `token` under a rename of its own, and
		// `Reader` beneath `Sub` reads `Sub`'s. `Sub` is declared at the seam's own root and handed `Detail`'s rename.
		try await expectTreesValues(fixtureFiles: [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let authToken: Secret", "@Instantiated let screen: Screen"]),
			"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let left: Left"]),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"]),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Secret.self, onlyIfAvailable: true) let authToken: Secret?"#, "@Instantiated let sub: Sub"]),
			"Sub.swift": seamFixtureType(named: "Sub", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "authToken", ofType: Secret?.self, onlyIfAvailable: true) let authToken: (any Auth)?"#, "@Instantiated let reader: Reader"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let authToken: (any Auth)?"]),
			"Secret.swift": seamFixtureType(named: "Secret", isFinalClass: true, declarations: [], conformances: ", Auth"),
			"File.swift": "public protocol Auth {}",
		], treeFiles: [
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_token: @autoclosure @escaping () -> Secret?) {
			        let token = LazilyInstantiated<Secret?>(__safeDI_token)
			        @inline(never) func __safeDI_left() -> Left {
			            @inline(never) func __safeDI_detail() -> Detail {
			                let authToken: Secret? = token.instance // Declared as Detail.authToken
			                @inline(never) func __safeDI_sub() -> Sub {
			                    let authToken: (any Auth)? = authToken // Declared as Sub.authToken
			                    let reader = Reader(authToken: authToken)
			                    return Sub(authToken: authToken, reader: reader)
			                }
			                let sub: Sub = __safeDI_sub()
			                return Detail(authToken: authToken, sub: sub)
			            }
			            let detail: Detail = __safeDI_detail()
			            return Left(detail: detail)
			        }
			        let left: Left = __safeDI_left()
			        self.init(left: left)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_8763BEDE3E51EBC4 {}
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheTreesValues_whenRootHandsAFunctionThatReadsAnOptionalRenameOfAForwardedPropertyItsRead() async throws {
		// Approved difference 52: `C`, beneath the builder of `M`, which forwards `x`, renames `x` only if available. `C`
		// is declared at the root and handed `x`, where the tree nests it in `M`'s builder function.
		try await expectTreesValues(fixtureFiles: [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let p: P", "@Instantiated let x: X"]),
			"X.swift": seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Received let p: P"]),
			"P.swift": seamFixtureType(named: "P", isFinalClass: true, declarations: ["@Instantiated let mBuilder: Instantiator<M>", "@Instantiated let n: N"]),
			"N.swift": seamFixtureType(named: "N", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let x: X?"]),
			"M.swift": seamFixtureType(named: "M", isFinalClass: true, declarations: ["@Forwarded let x: X", "@Instantiated let c: C"]),
			"C.swift": seamFixtureType(named: "C", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?"#, "@Instantiated let d: D"]),
			"D.swift": seamFixtureType(named: "D", isFinalClass: true, declarations: ["@Received let y: X?"]),
		], treeFiles: [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_p() -> P {
			            func __safeDI_mBuilder(x: X) -> M {
			                func __safeDI_c() -> C {
			                    let y: X? = x // Declared as C.y
			                    let d = D(y: y)
			                    return C(y: y, d: d)
			                }
			                let c: C = __safeDI_c()
			                return M(x: x, c: c)
			            }
			            let mBuilder = Instantiator<M> {
			                __safeDI_mBuilder(x: $0)
			            }
			            let n = N(x: nil)
			            return P(mBuilder: mBuilder, n: n)
			        }
			        let p: P = __safeDI_p()
			        let x = X(p: p)
			        self.init(p: p, x: x)
			    }
			}
			""",
		], probes: [DifferentialValueProbe("Root().p.mBuilder.instantiate(Root().x)")])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The fixture of `generate_laysOutSeamsOwnRootAsTheTreeWritesIt_whenTwoPathsHandARenamesLabelOneAsAnOptionalDeferredParametersInstance`.
	private static let labelKeepingRenameFixtureFiles = [
		"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let authToken: Secret", "@Instantiated let screen: Screen"]),
		"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let reader: Reader", "@Instantiated let left: Left"]),
		"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"]),
		"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Secret.self, onlyIfAvailable: true) let authToken: Secret?"#, "@Instantiated let reader: Reader"]),
		"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "authToken", ofType: Secret?.self, onlyIfAvailable: true) let authToken: (any Auth)?"#]),
		"Secret.swift": seamFixtureType(named: "Secret", isFinalClass: true, declarations: [], conformances: ", Auth"),
		"File.swift": "public protocol Auth {}",
	]

	/// Expects the code node records lay out for `fixtureFiles` to differ from `treeFiles`, the files 2.4.4 and 2.4.5
	/// generate for it where they differ, by approved difference 52 alone, and to build the values the tree's code
	/// builds, in the order it creates them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectTreesValues(
		fixtureFiles: [String: String],
		treeFiles: [String: String],
		probes: [DifferentialValueProbe] = [DifferentialValueProbe("Root()")],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		for (path, treeText) in treeFiles.sorted(by: { $0.key < $1.key }) {
			let nodeRecordsText = try #require(generatedFiles[path], sourceLocation: sourceLocation)
			#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText)?.entries == [52], sourceLocation: sourceLocation)
		}
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(treeFiles) { $1 }),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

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
