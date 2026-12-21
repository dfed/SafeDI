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
	mutating func generate_readsTheWrapperItself_whenRenameIsOfALazyWrapperTheRootHolds() async throws {
		// `Reader` renames `value`, which `Root` holds as a `LazilyInstantiated<Value>`, as that wrapper type, so the rename
		// reads the wrapper, never its instance.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(value: LazilyInstantiated<Value>, reader: Reader) {
				        self.value = value
				        self.reader = reader
				    }
				    @Instantiated let value: LazilyInstantiated<Value>
				    @Instantiated let reader: Reader
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(renamed: LazilyInstantiated<Value>) {
				        self.renamed = renamed
				    }
				    @Received(fulfilledByDependencyNamed: "value", ofType: LazilyInstantiated<Value>.self) let renamed: LazilyInstantiated<Value>
				}
				""",
				"""
				@Instantiable
				public final class Value: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_value() -> Value {
		            Value()
		        }
		        let value = LazilyInstantiated<Value>(__safeDI_value)
		        func __safeDI_reader() -> Reader {
		            let renamed: LazilyInstantiated<Value> = value // Declared as Reader.renamed
		            return Reader(renamed: renamed)
		        }
		        let reader: Reader = __safeDI_reader()
		        self.init(value: value, reader: reader)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutOneFunctionTakingTheLabel_whenTwoCallsAnswerARenameOnlyIfAvailableApart() async throws {
		// `C` renames `x` only if available. `A` builds `C` where nothing declares `x`, and `B` where its own `x` is
		// declared: the tree writes a function per call, and the records write one, which takes `x` optionally, each call
		// passing its own answer.
		try await expectValuesOfOneFunction(fixtureFiles: [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let a: A", "@Instantiated let b: B"]),
			"A.swift": seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let c: C"]),
			"B.swift": seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let x: X", "@Instantiated let c: C"]),
			"C.swift": seamFixtureType(named: "C", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?"#]),
			"X.swift": seamFixtureType(named: "X", isFinalClass: true, declarations: []),
		], nodeRecordsFiles: [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_c(x: X?) -> C {
			            let y: X? = x // Declared as C.y
			            return C(y: y)
			        }
			        func __safeDI_a() -> A {
			            let c: C = __safeDI_c(x: nil)
			            return A(c: c)
			        }
			        let a: A = __safeDI_a()
			        func __safeDI_b() -> B {
			            let x = X()
			            let c: C = __safeDI_c(x: x)
			            return B(x: x, c: c)
			        }
			        let b: B = __safeDI_b()
			        self.init(a: a, b: b)
			    }
			}
			""",
		], treeFiles: [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_c() -> C {
			            let y: X? = nil // Declared as C.y
			            return C(y: y)
			        }
			        func __safeDI_a() -> A {
			            let c: C = __safeDI_c()
			            return A(c: c)
			        }
			        let a: A = __safeDI_a()
			        func __safeDI_c_(x: X) -> C {
			            let y: X? = x // Declared as C.y
			            return C(y: y)
			        }
			        func __safeDI_b() -> B {
			            let x = X()
			            let c: C = __safeDI_c_(x: x)
			            return B(x: x, c: c)
			        }
			        let b: B = __safeDI_b()
			        self.init(a: a, b: b)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachCallsAnswerToTheRename_whenTheCallThatSeesTheLabelIsReachedFirst() async throws {
		// `Note` renames `editorBuilder` only if available. The root builds `Note` where nothing declares it, and `Page`,
		// declared after, builds it beneath its own `editorBuilder`. Every call of the rename's one statement reads the
		// function's parameter, whichever call the answers reach first.
		try await expectValuesOfOneFunction(fixtureFiles: [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let noteBuilder: Instantiator<Note>", "@Instantiated let pageBuilder: Instantiator<Page>"]),
			"Page.swift": seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Instantiated let draft: Note", "@Received let noteBuilder: Instantiator<Note>", #"@Received(fulfilledByDependencyNamed: "noteBuilder", ofType: Instantiator<Note>.self) let editorBuilder: Instantiator<Note>"#]),
			"Note.swift": seamFixtureType(named: "Note", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "editorBuilder", ofType: Instantiator<Note>.self, onlyIfAvailable: true) let editor: Instantiator<Note>?"#]),
		], nodeRecordsFiles: [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_noteBuilder(editorBuilder: Instantiator<Note>?) -> Note {
			            let editor: Instantiator<Note>? = editorBuilder // Declared as Note.editor
			            return Note(editor: editor)
			        }
			        let noteBuilder = Instantiator<Note> {
			            __safeDI_noteBuilder(editorBuilder: nil)
			        }
			        func __safeDI_pageBuilder() -> Page {
			            let editorBuilder: Instantiator<Note> = noteBuilder // Declared as Page.editorBuilder
			            let draft: Note = __safeDI_noteBuilder(editorBuilder: editorBuilder)
			            return Page(draft: draft, noteBuilder: noteBuilder, editorBuilder: editorBuilder)
			        }
			        let pageBuilder = Instantiator<Page>(__safeDI_pageBuilder)
			        self.init(noteBuilder: noteBuilder, pageBuilder: pageBuilder)
			    }
			}
			""",
		], treeFiles: [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_noteBuilder() -> Note {
			            let editor: Instantiator<Note>? = nil // Declared as Note.editor
			            return Note(editor: editor)
			        }
			        let noteBuilder = Instantiator<Note>(__safeDI_noteBuilder)
			        func __safeDI_draft(editorBuilder: Instantiator<Note>) -> Note {
			            let editor: Instantiator<Note>? = editorBuilder // Declared as Note.editor
			            return Note(editor: editor)
			        }
			        func __safeDI_pageBuilder() -> Page {
			            let editorBuilder: Instantiator<Note> = noteBuilder // Declared as Page.editorBuilder
			            let draft: Note = __safeDI_draft(editorBuilder: editorBuilder)
			            return Page(draft: draft, noteBuilder: noteBuilder, editorBuilder: editorBuilder)
			        }
			        let pageBuilder = Instantiator<Page>(__safeDI_pageBuilder)
			        self.init(noteBuilder: noteBuilder, pageBuilder: pageBuilder)
			    }
			}
			""",
		], probes: [DifferentialValueProbe("Root().noteBuilder.instantiate()"), DifferentialValueProbe("Root().pageBuilder.instantiate()")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToTheRenameWhereTheSeamsParameterIsHiddenByTheLabelBuiltLater_whenAnotherCallSeesTheParameter() async throws {
		// `Detail` renames `token` only if available. `Screen`'s `early` sees the seam's parameter `token`; `Left`'s `early` is
		// built before `Left`'s `token`, whose `Token` receives it, so it sees the parameter only behind that `token`, built
		// later, and its rename is `nil`. The two calls of `Early`'s one function answer the label apart: the call that sees
		// the parameter only hidden passes `nil`, as 2.4.5 binds the rename there, not the parameter's name.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let early: Early", "@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
			"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?", "@Instantiated let early: Early", "@Instantiated let auth: Token", "@Instantiated let left: Left"]),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let early: Early", "@Instantiated let token: Token"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: ["@Received let early: Early"]),
			"Early.swift": seamFixtureType(named: "Early", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"]),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#]),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil, nil, nil], "\(reports.map(\.everyRefusal))")
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token?) {
		        @inline(never) func __safeDI_early(token: Token?) -> Early {
		            let detail: Detail = __safeDI_detail(token: token)
		            return Early(detail: detail)
		        }
		        @inline(never) func __safeDI_detail(token: Token?) -> Detail {
		            let auth: Token? = token // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        let early: Early = __safeDI_early(token: token)
		        let auth = Token(early: early)
		        @inline(never) func __safeDI_left() -> Left {
		            let early: Early = __safeDI_early(token: nil)
		            let token = Token(early: early)
		            return Left(early: early, token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(token: token, early: early, auth: auth, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_029593DA1BB2FBD5 {}
		}
		""", "Unexpected output \(generatedFiles["Screen+SafeDI.swift"] ?? "")")
		// 2.4.5's tree writes a function per call: the parameter beneath `Screen`, `nil` beneath `Left`'s `early`.
		let treeScreenFile = generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token?) {
		        @inline(never) func __safeDI_early() -> Early {
		            let detail: Detail = __safeDI_detail()
		            return Early(detail: detail)
		        }
		        @inline(never) func __safeDI_detail() -> Detail {
		            let auth: Token? = token // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        let early: Early = __safeDI_early()
		        let auth = Token(early: early)
		        @inline(never) func __safeDI_early_() -> Early {
		            let detail: Detail = __safeDI_detail_()
		            return Early(detail: detail)
		        }
		        @inline(never) func __safeDI_detail_() -> Detail {
		            let auth: Token? = nil // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let early: Early = __safeDI_early_()
		            let token = Token(early: early)
		            return Left(early: early, token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(token: token, early: early, auth: auth, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_029593DA1BB2FBD5 {}
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Screen+SafeDI.swift": treeScreenFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().screen.early.detail.auth"),
				DifferentialValueProbe("Root().screen.left.early.detail.auth"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToTheRenameWhereTheSeamsParameterIsHiddenByTheLabelBeingBuilt_whenAnotherCallSeesTheLabel() async throws {
		// `Detail` renames `token` only if available. `Left` builds `token`, whose `Detail` sees the seam's parameter `token`
		// only behind `Left`'s own `token`, still being built, so its rename is `nil`; `Left`'s `auth`, built after, sees
		// `Left`'s `token`. The two calls of `Token`'s one function answer the label apart: the call that sees the seam's
		// parameter only hidden passes `nil`, as 2.4.5 binds the rename there, not the parameter's name.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
			"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?", "@Instantiated let left: Left"]),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let auth: LazilyInstantiated<Token>", "@Instantiated let token: Token"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"]),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#]),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil, nil, nil], "\(reports.map(\.everyRefusal))")
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token?) {
		        @inline(never) func __safeDI_token(token: Token?) -> Token {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(token: token)
		            }
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder(token: Token?) -> Detail {
		            let auth: Token? = token // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let token: Token = __safeDI_token(token: nil)
		            let auth = LazilyInstantiated<Token> {
		                __safeDI_token(token: token)
		            }
		            return Left(auth: auth, token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(token: token, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_029593DA1BB2FBD5 {}
		}
		""", "Unexpected output \(generatedFiles["Screen+SafeDI.swift"] ?? "")")
		// 2.4.5's tree writes a function per call: `nil` beneath `Left`'s `token`, `Left`'s `token` beneath its `auth`.
		let treeScreenFile = generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token?) {
		        @inline(never) func __safeDI_token_() -> Token {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder() -> Detail {
		            let auth: Token? = nil // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) func __safeDI_auth(token: Token) -> Token {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder_(token: token)
		            }
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder_(token: Token) -> Detail {
		            let auth: Token? = token // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let token: Token = __safeDI_token_()
		            let auth = LazilyInstantiated<Token> {
		                __safeDI_auth(token: token)
		            }
		            return Left(auth: auth, token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(token: token, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_029593DA1BB2FBD5 {}
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Screen+SafeDI.swift": treeScreenFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().screen.left.token.detailBuilder.instantiate()"),
				DifferentialValueProbe("Root().screen.left.auth.instance.detailBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheSeamsDeferredParameterToTheRenameAndNilWhereItIsHiddenByTheLabelBeingBuilt_whenTheSeamTakesTheLabel() async throws {
		// `Detail` renames `token` only if available, and `Reader` beside it receives `token` only if available, so `Screen`'s
		// own root takes `token` as a deferred parameter. `Screen`'s `auth` sees it, and `Left`'s `token` hides it while it is
		// built. The two calls of `Token`'s one function answer the label apart: the first passes the parameter's memo, the
		// second `nil`, and both reads go through the optional memo, as 2.4.5's two copies read it.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
			"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let auth: Token", "@Instantiated let left: Left"]),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let token: Token"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"]),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#, "@Instantiated let reader: Reader"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil, nil, nil], "\(reports.map(\.everyRefusal))")
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token __safeDI_token_: @autoclosure @escaping () -> Token?) {
		        let token = LazilyInstantiated<Token?>(__safeDI_token_)
		        @inline(never) func __safeDI_auth(token: LazilyInstantiated<Token?>?) -> Token {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(token: token)
		            }
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder(token: LazilyInstantiated<Token?>?) -> Detail {
		            let auth: Token? = token?.instance ?? nil // Declared as Detail.auth
		            let reader = Reader(token: token?.instance ?? nil)
		            return Detail(auth: auth, reader: reader)
		        }
		        let auth: Token = __safeDI_auth(token: token)
		        @inline(never) func __safeDI_left() -> Left {
		            let token: Token = __safeDI_auth(token: nil)
		            return Left(token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(auth: auth, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_F046DCFB1718557F {}
		}
		""", "Unexpected output \(generatedFiles["Screen+SafeDI.swift"] ?? "")")
		// 2.4.5's tree writes a copy per call: the memo's instance beneath `auth`, `nil` beneath `Left`'s `token`.
		let treeScreenFile = generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token __safeDI_token_: @autoclosure @escaping () -> Token?) {
		        let token = LazilyInstantiated<Token?>(__safeDI_token_)
		        @inline(never) func __safeDI_detailBuilder() -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            let reader = Reader(token: token.instance)
		            return Detail(auth: auth, reader: reader)
		        }
		        @inline(never) func __safeDI_auth() -> Token {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Token(detailBuilder: detailBuilder)
		        }
		        let auth: Token = __safeDI_auth()
		        @inline(never) func __safeDI_token() -> Token {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder_)
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) func __safeDI_detailBuilder_() -> Detail {
		            let auth: Token? = nil // Declared as Detail.auth
		            let reader = Reader(token: nil)
		            return Detail(auth: auth, reader: reader)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let token: Token = __safeDI_token()
		            return Left(token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(auth: auth, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_F046DCFB1718557F {}
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Screen+SafeDI.swift": treeScreenFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().screen.auth.detailBuilder.instantiate()"),
				DifferentialValueProbe("Root().screen.left.token.detailBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheRenamedLazyWrappersInstanceThroughTheOptionalParameter_whenOneCallOfTheFunctionSeesNoWrapper() async throws {
		// `Detail` renames `token` only if available, and `Hub`, which builds it, is built beneath `Left`, which declares no
		// `token`, and beneath `Right`, which declares it lazily. `Hub`'s one function takes the wrapper as an optional
		// parameter, `nil` from `Left`'s call: the rename reads the instance through it, as 2.4.5's two copies read `nil` and
		// the instance.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let hub: Hub"]),
			"Right.swift": seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let hub: Hub"]),
			"Hub.swift": seamFixtureType(named: "Hub", isFinalClass: true, declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"]),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hub(token: LazilyInstantiated<Token?>) -> Hub {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(token: token)
		            }
		            return Hub(detailBuilder: detailBuilder)
		        }
		        func __safeDI_detailBuilder(token: LazilyInstantiated<Token?>) -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_left() -> Left {
		            let hub: Hub = __safeDI_hub(token: LazilyInstantiated<Token?> { nil })
		            return Left(hub: hub)
		        }
		        let left: Left = __safeDI_left()
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_right() -> Right {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let hub: Hub = __safeDI_hub(token: LazilyInstantiated<Token?> { token.instance })
		            return Right(token: token, hub: hub)
		        }
		        let right: Right = __safeDI_right()
		        self.init(left: left, right: right)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.5's tree writes a copy of `Hub`'s function per call: `nil` beneath `Left`, the instance beneath `Right`.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hub() -> Hub {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Hub(detailBuilder: detailBuilder)
		        }
		        func __safeDI_detailBuilder() -> Detail {
		            let auth: Token? = nil // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_left() -> Left {
		            let hub: Hub = __safeDI_hub()
		            return Left(hub: hub)
		        }
		        let left: Left = __safeDI_left()
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_hub_(token: LazilyInstantiated<Token>) -> Hub {
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder_(token: token)
		            }
		            return Hub(detailBuilder: detailBuilder)
		        }
		        func __safeDI_detailBuilder_(token: LazilyInstantiated<Token>) -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_right() -> Right {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let hub: Hub = __safeDI_hub_(token: token)
		            return Right(token: token, hub: hub)
		        }
		        let right: Right = __safeDI_right()
		        self.init(left: left, right: right)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().left.hub.detailBuilder.instantiate().auth"),
				DifferentialValueProbe("Root().right.hub.detailBuilder.instantiate().auth"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheRenamedSendableLazyWrappersInstanceFromTheWrapper_whenTheFunctionsSendableCopyTakesItNonOptional() async throws {
		// As above, with `Token` held as a `SendableLazilyInstantiated` and a `SendableInstantiator<Hub>` beside it in
		// `Right`: `Hub`'s plain function takes the wrapper optionally, `nil` from `Left`'s call, and its `@Sendable` copy,
		// which only `Right`'s builder calls, takes it non-optional, where the rename reads the instance from the wrapper.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let middle: Middle", "@Instantiated let right: Right"], conformances: ", Sendable"),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let hub: Hub"], conformances: ", Sendable"),
			"Middle.swift": seamFixtureType(named: "Middle", isFinalClass: true, declarations: ["@Instantiated let token: SendableLazilyInstantiated<Token>", "@Instantiated let hub: Hub"], conformances: ", Sendable"),
			"Right.swift": seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let token: SendableLazilyInstantiated<Token>", "@Instantiated let hubBuilder: SendableInstantiator<Hub>"], conformances: ", Sendable"),
			"Hub.swift": seamFixtureType(named: "Hub", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"], conformances: ", Sendable"),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#], conformances: ", Sendable"),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Sendable"),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hub(token: SendableLazilyInstantiated<Token?>) -> Hub {
		            let detail: Detail = __safeDI_detail(token: token)
		            return Hub(detail: detail)
		        }
		        func __safeDI_detail(token: SendableLazilyInstantiated<Token?>) -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_left() -> Left {
		            let hub: Hub = __safeDI_hub(token: SendableLazilyInstantiated<Token?> { nil })
		            return Left(hub: hub)
		        }
		        let left: Left = __safeDI_left()
		        @Sendable nonisolated func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_middle() -> Middle {
		            let token = SendableLazilyInstantiated<Token>(__safeDI_token)
		            let hub: Hub = __safeDI_hub(token: SendableLazilyInstantiated<Token?> { token.instance })
		            return Middle(token: token, hub: hub)
		        }
		        let middle: Middle = __safeDI_middle()
		        @Sendable nonisolated func __safeDI_hubBuilder(token: SendableLazilyInstantiated<Token>) -> Hub {
		            let detail: Detail = __safeDI_detail_(token: token)
		            return Hub(detail: detail)
		        }
		        @Sendable nonisolated func __safeDI_detail_(token: SendableLazilyInstantiated<Token>) -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_right() -> Right {
		            let token = SendableLazilyInstantiated<Token>(__safeDI_token)
		            let hubBuilder = SendableInstantiator<Hub> {
		                __safeDI_hubBuilder(token: token)
		            }
		            return Right(token: token, hubBuilder: hubBuilder)
		        }
		        let right: Right = __safeDI_right()
		        self.init(left: left, middle: middle, right: right)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.5's tree writes a copy of `Hub`'s function per call: `nil` beneath `Left`, the instance beneath `Middle` and
		// in `Right`'s `@Sendable` builder.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hub() -> Hub {
		            let detail: Detail = __safeDI_detail()
		            return Hub(detail: detail)
		        }
		        func __safeDI_detail() -> Detail {
		            let auth: Token? = nil // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_left() -> Left {
		            let hub: Hub = __safeDI_hub()
		            return Left(hub: hub)
		        }
		        let left: Left = __safeDI_left()
		        @Sendable nonisolated func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_hub_(token: SendableLazilyInstantiated<Token>) -> Hub {
		            let detail: Detail = __safeDI_detail_(token: token)
		            return Hub(detail: detail)
		        }
		        func __safeDI_detail_(token: SendableLazilyInstantiated<Token>) -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_middle() -> Middle {
		            let token = SendableLazilyInstantiated<Token>(__safeDI_token)
		            let hub: Hub = __safeDI_hub_(token: token)
		            return Middle(token: token, hub: hub)
		        }
		        let middle: Middle = __safeDI_middle()
		        @Sendable nonisolated func __safeDI_hubBuilder(token: SendableLazilyInstantiated<Token>) -> Hub {
		            let detail: Detail = __safeDI_detail__(token: token)
		            return Hub(detail: detail)
		        }
		        @Sendable nonisolated func __safeDI_detail__(token: SendableLazilyInstantiated<Token>) -> Detail {
		            let auth: Token? = token.instance // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        func __safeDI_right() -> Right {
		            let token = SendableLazilyInstantiated<Token>(__safeDI_token)
		            let hubBuilder = SendableInstantiator<Hub> {
		                __safeDI_hubBuilder(token: token)
		            }
		            return Right(token: token, hubBuilder: hubBuilder)
		        }
		        let right: Right = __safeDI_right()
		        self.init(left: left, middle: middle, right: right)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().left.hub.detail.auth"),
				DifferentialValueProbe("Root().middle.hub.detail.auth"),
				DifferentialValueProbe("Root().right.hubBuilder.instantiate().detail.auth"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToTheSendableBuilderOfTheRenameWhereTheSeamsParameterIsHiddenByTheLabelBeingBuilt_whenTheTypeIsBuiltTwoWays() async throws {
		// `Detail` renames `token` only if available, in a `@Sendable` builder of `Token`. `Screen`'s `auth` builds a `Token`
		// that sees the seam's parameter `token`; `Left`'s `token` builds one beneath itself, still being built, which hides it.
		// The two `Token`s are built apart, and the builder of `Detail` is one function taking the label: the hidden `Token`
		// hands it on as its own answer, which every call of it answers `nil`, so it passes `nil`, as 2.4.5 binds the rename
		// there, not the parameter's name.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"], conformances: ", Sendable"),
			"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?", "@Instantiated let auth: SendableInstantiator<Token>", "@Instantiated let left: Left"], conformances: ", Sendable"),
			"Left.swift": seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let token: Token"], conformances: ", Sendable"),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: ["@Instantiated let detailBuilder: SendableInstantiator<Detail>"], conformances: ", Sendable"),
			"Detail.swift": seamFixtureType(named: "Detail", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#], conformances: ", Sendable"),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil, nil, nil], "\(reports.map(\.everyRefusal))")
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token?) {
		        @inline(never) @Sendable nonisolated func __safeDI_detailBuilder(token: Token?) -> Detail {
		            let auth: Token? = token // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_auth() -> Token {
		            let detailBuilder = SendableInstantiator<Detail> {
		                __safeDI_detailBuilder(token: token)
		            }
		            return Token(detailBuilder: detailBuilder)
		        }
		        let auth = SendableInstantiator<Token>(__safeDI_auth)
		        @inline(never) func __safeDI_token() -> Token {
		            let detailBuilder = SendableInstantiator<Detail> {
		                __safeDI_detailBuilder(token: nil)
		            }
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let token: Token = __safeDI_token()
		            return Left(token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(token: token, auth: auth, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_029593DA1BB2FBD5 {}
		}
		""", "Unexpected output \(generatedFiles["Screen+SafeDI.swift"] ?? "")")
		// 2.4.5's tree writes a builder per `Token`: the seam's parameter beneath `auth`, `nil` beneath `Left`'s `token`.
		let treeScreenFile = generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token?) {
		        @inline(never) @Sendable nonisolated func __safeDI_detailBuilder() -> Detail {
		            let auth: Token? = token // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_auth() -> Token {
		            let detailBuilder = SendableInstantiator<Detail>(__safeDI_detailBuilder)
		            return Token(detailBuilder: detailBuilder)
		        }
		        let auth = SendableInstantiator<Token>(__safeDI_auth)
		        @inline(never) func __safeDI_token_() -> Token {
		            let detailBuilder = SendableInstantiator<Detail>(__safeDI_detailBuilder_)
		            return Token(detailBuilder: detailBuilder)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_detailBuilder_() -> Detail {
		            let auth: Token? = nil // Declared as Detail.auth
		            return Detail(auth: auth)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let token: Token = __safeDI_token_()
		            return Left(token: token)
		        }
		        let left: Left = __safeDI_left()
		        self.init(token: token, auth: auth, left: left)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_029593DA1BB2FBD5 {}
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Screen+SafeDI.swift": treeScreenFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().screen.auth.instantiate().detailBuilder.instantiate()"),
				DifferentialValueProbe("Root().screen.left.token.detailBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheCycleParameterAsAValue_whenARenameOnlyIfAvailableIsReadInAFunctionWhoseCallsHoldItsLabelLazilyAndByValue() async throws {
		// `Reader` renames `token` only if available as `auth`. The root holds `token` lazily and `Holder`, which `Reader` builds,
		// holds it by value, and both build `Reader` with an instantiator: its one function takes `token` as an optional value,
		// which the root's call passes as its wrapper's instance. The rename reads the parameter, as 2.4.6 does, never the
		// instance of a wrapper the function does not take.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let readerBuilder: Instantiator<Reader>", "@Instantiated let token: LazilyInstantiated<Token>"]),
			"Holder.swift": seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let readerBuilder: Instantiator<Reader>"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?"#, "@Instantiated let holder: Holder"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = LazilyInstantiated<Token>(__safeDI_token)
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>) -> Reader {
		            let auth: Token? = token.instance // Declared as Reader.auth
		            let holder: Holder = __safeDI_holder()
		            return Reader(auth: auth, holder: holder)
		        }
		        func __safeDI_holder() -> Holder {
		            let token = Token()
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: LazilyInstantiated<Token> { token })
		            }
		            return Holder(token: token, readerBuilder: readerBuilder)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(token: token)
		        }
		        self.init(readerBuilder: readerBuilder, token: token)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.6's tree, which reads the parameter in each copy of the function it writes.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = LazilyInstantiated<Token>(__safeDI_token)
		        func __safeDI_readerBuilder(token: Token?) -> Reader {
		            let auth: Token? = token // Declared as Reader.auth
		            func __safeDI_holder() -> Holder {
		                let token = Token()
		                let readerBuilder = Instantiator<Reader> {
		                    __safeDI_readerBuilder(token: token)
		                }
		                return Holder(token: token, readerBuilder: readerBuilder)
		            }
		            let holder: Holder = __safeDI_holder()
		            return Reader(auth: auth, holder: holder)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(token: token.instance)
		        }
		        self.init(readerBuilder: readerBuilder, token: token)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().readerBuilder.instantiate().auth"),
				DifferentialValueProbe("Root().readerBuilder.instantiate().holder.readerBuilder.instantiate().auth"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheCycleParameterAsAValue_whenARequiredRenameIsReadInAFunctionTakingItsLabelByValue() async throws {
		// `Reader` renames `token`, required, as `auth`. `Hub` holds `token` lazily and is built under two labels, and each
		// build hands `Reader`'s one function its wrapper's instance, so the function takes `token` by value. The rename reads
		// the parameter, as 2.4.6 does, never the instance of a wrapper the function does not take.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shelf: Shelf"]),
			"Shelf.swift": seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated let outerHub: Hub"]),
			"Hub.swift": seamFixtureType(named: "Hub", isFinalClass: true, declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let readerBuilder: Instantiator<Reader>"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Instantiated let inner: Inner", #"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self) let auth: Token"#]),
			"Inner.swift": seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let hub: Hub"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_outerHub() -> Hub {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: token)
		            }
		            return Hub(token: token, readerBuilder: readerBuilder)
		        }
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>) -> Reader {
		            let inner: Inner = __safeDI_inner()
		            let auth: Token = token.instance // Declared as Reader.auth
		            return Reader(inner: inner, auth: auth)
		        }
		        func __safeDI_inner() -> Inner {
		            let hub: Hub = __safeDI_outerHub()
		            return Inner(hub: hub)
		        }
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_shelf() -> Shelf {
		            let outerHub: Hub = __safeDI_outerHub()
		            return Shelf(outerHub: outerHub)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.6's tree, which reads the parameter in each copy of the function it writes.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_shelf() -> Shelf {
		            func __safeDI_outerHub() -> Hub {
		                func __safeDI_token() -> Token {
		                    Token()
		                }
		                let token = LazilyInstantiated<Token>(__safeDI_token)
		                func __safeDI_readerBuilder(token: Token) -> Reader {
		                    func __safeDI_inner() -> Inner {
		                        func __safeDI_hub() -> Hub {
		                            func __safeDI_token() -> Token {
		                                Token()
		                            }
		                            let token = LazilyInstantiated<Token>(__safeDI_token)
		                            let readerBuilder = Instantiator<Reader> {
		                                __safeDI_readerBuilder(token: token.instance)
		                            }
		                            return Hub(token: token, readerBuilder: readerBuilder)
		                        }
		                        let hub: Hub = __safeDI_hub()
		                        return Inner(hub: hub)
		                    }
		                    let inner: Inner = __safeDI_inner()
		                    let auth: Token = token // Declared as Reader.auth
		                    return Reader(inner: inner, auth: auth)
		                }
		                let readerBuilder = Instantiator<Reader> {
		                    __safeDI_readerBuilder(token: token.instance)
		                }
		                return Hub(token: token, readerBuilder: readerBuilder)
		            }
		            let outerHub: Hub = __safeDI_outerHub()
		            return Shelf(outerHub: outerHub)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        self.init(shelf: shelf)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().shelf.outerHub.readerBuilder.instantiate().auth"),
				DifferentialValueProbe("Root().shelf.outerHub.readerBuilder.instantiate().inner.hub.readerBuilder.instantiate().auth"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheCycleParameterAsAValue_whenARequiredRenameIsReadInAFunctionWhoseCallsHoldItsLabelLazilyAndByValue() async throws {
		// `Reader` renames `token`, required, as `auth`. `Hub` holds `token` lazily and `Holder`, which `Reader` builds, holds
		// it by value, and both build `Reader` with an instantiator: its one function takes `token` by value. The rename reads
		// the parameter, as 2.4.6 does, never the instance of a wrapper the function does not take.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: LazilyInstantiated<Screen>"]),
			"Screen.swift": seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let hubBuilder: Instantiator<Hub>"]),
			"Hub.swift": seamFixtureType(named: "Hub", isFinalClass: true, declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let readerBuilder: Instantiator<Reader>"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Instantiated let holderBuilder: Instantiator<Holder>", #"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self) let auth: Token"#]),
			"Holder.swift": seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let readerBuilder: Instantiator<Reader>"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hubBuilder() -> Hub {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: token)
		            }
		            return Hub(token: token, readerBuilder: readerBuilder)
		        }
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>) -> Reader {
		            let holderBuilder = Instantiator<Holder>(__safeDI_holderBuilder)
		            let auth: Token = token.instance // Declared as Reader.auth
		            return Reader(holderBuilder: holderBuilder, auth: auth)
		        }
		        func __safeDI_holderBuilder() -> Holder {
		            let token = Token()
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: LazilyInstantiated<Token> { token })
		            }
		            return Holder(token: token, readerBuilder: readerBuilder)
		        }
		        func __safeDI_screen() -> Screen {
		            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
		            return Screen(hubBuilder: hubBuilder)
		        }
		        let screen = LazilyInstantiated<Screen>(__safeDI_screen)
		        self.init(screen: screen)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.6's tree, which reads the parameter in each copy of the function it writes.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_screen() -> Screen {
		            func __safeDI_hubBuilder() -> Hub {
		                func __safeDI_token() -> Token {
		                    Token()
		                }
		                let token = LazilyInstantiated<Token>(__safeDI_token)
		                func __safeDI_readerBuilder(token: Token) -> Reader {
		                    func __safeDI_holderBuilder() -> Holder {
		                        let token = Token()
		                        let readerBuilder = Instantiator<Reader> {
		                            __safeDI_readerBuilder(token: token)
		                        }
		                        return Holder(token: token, readerBuilder: readerBuilder)
		                    }
		                    let holderBuilder = Instantiator<Holder>(__safeDI_holderBuilder)
		                    let auth: Token = token // Declared as Reader.auth
		                    return Reader(holderBuilder: holderBuilder, auth: auth)
		                }
		                let readerBuilder = Instantiator<Reader> {
		                    __safeDI_readerBuilder(token: token.instance)
		                }
		                return Hub(token: token, readerBuilder: readerBuilder)
		            }
		            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
		            return Screen(hubBuilder: hubBuilder)
		        }
		        let screen = LazilyInstantiated<Screen>(__safeDI_screen)
		        self.init(screen: screen)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().screen.instance.hubBuilder.instantiate().readerBuilder.instantiate().auth"),
				DifferentialValueProbe("Root().screen.instance.hubBuilder.instantiate().readerBuilder.instantiate().holderBuilder.instantiate().readerBuilder.instantiate().auth"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheOptionalWrappersInstanceThroughItsOptional_whenALabelKeepingRenameIsReadInAFunctionTakingTheWrapperOptionally() async throws {
		// `Reader` renames `token` only if available under its own label, erased to `any Credential`. The root builds `Reader`
		// where no `token` is declared, and `Panel`, which `Reader` builds, holds `token` lazily and builds `Reader` again: its one
		// function takes the wrapper optionally, `nil` from the root's call. The rename reads the instance through the optional,
		// never from a wrapper it takes as an optional.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let reader: Reader"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>", #"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let token: (any Credential)?"#]),
			"Panel.swift": seamFixtureType(named: "Panel", isFinalClass: true, declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let readerBuilder: Instantiator<Reader>"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Credential"),
			"Credential.swift": "public protocol Credential {}",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_reader(token_above: LazilyInstantiated<Token?>) -> Reader {
		            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		            let token: (any Credential)? = token_above.instance // Declared as Reader.token
		            return Reader(panelBuilder: panelBuilder, token: token)
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_reader(token_above: LazilyInstantiated<Token?> { token.instance })
		            }
		            return Panel(token: token, readerBuilder: readerBuilder)
		        }
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let reader: Reader = __safeDI_reader(token_above: LazilyInstantiated<Token?> { nil })
		        self.init(reader: reader)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.6's tree, which reads the parameter in each copy of the function it writes.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_panelBuilder() -> Panel {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: token)
		            }
		            return Panel(token: token, readerBuilder: readerBuilder)
		        }
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>) -> Reader {
		            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		            let token: (any Credential)? = token.instance // Declared as Reader.token
		            return Reader(panelBuilder: panelBuilder, token: token)
		        }
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_reader() -> Reader {
		            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		            let token: (any Credential)? = nil // Declared as Reader.token
		            return Reader(panelBuilder: panelBuilder, token: token)
		        }
		        let reader: Reader = __safeDI_reader()
		        self.init(reader: reader)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().reader.token"),
				DifferentialValueProbe("Root().reader.panelBuilder.instantiate().readerBuilder.instantiate().token"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	mutating func generate_readsTheCycleParameterAsAValue_whenASeamsRenameOnlyIfAvailableIsReadInAFunctionTakingItsLabelByValue() async throws {
		// `Reader` renames `token` only if available, erased to `any Credential`. The seam `Screen` takes `token` as a deferred
		// parameter, and `Next`, which `Holder` builds after its own `token`, builds `Reader` again: `Reader`'s one function takes
		// `token` by value, which the seam's call passes as its memo's instance. The rename reads the parameter, never the
		// instance of a wrapper the function does not take.
		let fixtureFiles = [
			"Screen.swift": seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let reader: Reader"]),
			"Holder.swift": seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let nextBuilder: Instantiator<Next>", "@Instantiated let token: Token"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let token: (any Credential)?"#, "@Instantiated let holder: Holder"]),
			"Next.swift": seamFixtureType(named: "Next", isFinalClass: true, declarations: ["@Instantiated let reader: Reader"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Credential"),
			"Credential.swift": "public protocol Credential {}",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token __safeDI_token_: @autoclosure @escaping () -> Token?) {
		        let token = LazilyInstantiated<Token?>(__safeDI_token_)
		        @inline(never) func __safeDI_reader(token: Token?) -> Reader {
		            let token: (any Credential)? = token // Declared as Reader.token
		            let holder: Holder = __safeDI_holder()
		            return Reader(token: token, holder: holder)
		        }
		        @inline(never) func __safeDI_holder() -> Holder {
		            let token = Token()
		            let nextBuilder = Instantiator<Next> {
		                __safeDI_nextBuilder(token: token)
		            }
		            return Holder(nextBuilder: nextBuilder, token: token)
		        }
		        @inline(never) func __safeDI_nextBuilder(token: Token) -> Next {
		            let reader: Reader = __safeDI_reader(token: token)
		            return Next(reader: reader)
		        }
		        let reader: Reader = __safeDI_reader(token: token.instance)
		        self.init(reader: reader)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_F046DCFB1718557F {}
		}
		""", "Unexpected output \(generatedFiles["Screen+SafeDI.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_mapsTheOptionalCycleParameter_whenAnErasedRenameOnlyIfAvailableIsReadInAFunctionWhoseCallsHoldItsLabelLazilyAndByValue() async throws {
		// As above, but `Reader`'s rename erases `token` to `AnyToken`. The function takes `token` as an optional value, so the
		// rename maps it, as 2.4.5 does, never passing a `Token?` to `AnyToken`'s initializer.
		let fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let readerBuilder: Instantiator<Reader>", "@Instantiated let token: LazilyInstantiated<Token>"]),
			"Holder.swift": seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let readerBuilder: Instantiator<Reader>"]),
			"Reader.swift": seamFixtureType(named: "Reader", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, erasedToConcreteExistential: true, onlyIfAvailable: true) let auth: AnyToken?"#, "@Instantiated let holder: Holder"]),
			"Token.swift": seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
			"AnyToken.swift": """
			public final class AnyToken {
			    public init(_ token: Token) {
			        self.token = token
			    }

			    public let token: Token
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = LazilyInstantiated<Token>(__safeDI_token)
		        func __safeDI_readerBuilder(token: LazilyInstantiated<Token>) -> Reader {
		            let auth: AnyToken? = AnyToken(token.instance) // Declared as Reader.auth
		            let holder: Holder = __safeDI_holder()
		            return Reader(auth: auth, holder: holder)
		        }
		        func __safeDI_holder() -> Holder {
		            let token = Token()
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(token: LazilyInstantiated<Token> { token })
		            }
		            return Holder(token: token, readerBuilder: readerBuilder)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(token: token)
		        }
		        self.init(readerBuilder: readerBuilder, token: token)
		    }
		}
		""", "Unexpected output \(generatedFiles["Root+SafeDI.swift"] ?? "")")
		// 2.4.5's tree, which maps the parameter in each copy of the function it writes.
		let treeRootFile = generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = LazilyInstantiated<Token>(__safeDI_token)
		        func __safeDI_readerBuilder(token: Token?) -> Reader {
		            let auth: AnyToken? = (token as Token?).map { AnyToken($0) } // Declared as Reader.auth
		            func __safeDI_holder() -> Holder {
		                let token = Token()
		                let readerBuilder = Instantiator<Reader> {
		                    __safeDI_readerBuilder(token: token)
		                }
		                return Holder(token: token, readerBuilder: readerBuilder)
		            }
		            let holder: Holder = __safeDI_holder()
		            return Reader(auth: auth, holder: holder)
		        }
		        let readerBuilder = Instantiator<Reader> {
		            __safeDI_readerBuilder(token: token.instance)
		        }
		        self.init(readerBuilder: readerBuilder, token: token)
		    }
		}
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": treeRootFile]) { $1 }),
			probes: [
				DifferentialValueProbe("Root().readerBuilder.instantiate().auth?.token"),
				DifferentialValueProbe("Root().readerBuilder.instantiate().holder.readerBuilder.instantiate().auth?.token"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameOnlyIfAvailableToNilInSendableBuilder_whenBuilderDeclaresFulfillingLabelAfterReader() async throws {
		// `Session`, built by a `SendableInstantiator`, builds `cache` before `store`, which `Cache` renames only if available:
		// 2.4.5 binds the rename to `nil` there, while the root's own `cache`, built after the root's `store`, reads that
		// `store`. The `@Sendable` function of `Session`'s `cache` is declared in the root's body after the root's `store`,
		// and still reads `nil`, since no call of it provides `store`.
		let (output, reports) = try await Self.observingRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.renameInSendableBuilderFixtureFiles(rootDeclarations: [
				"@Instantiated let cache: Cache",
				"@Instantiated let sessionBuilder: SendableInstantiator<Session>",
				"@Instantiated let store: Store",
			]), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let store = Store(cache: nil)
		        func __safeDI_cache() -> Cache {
		            let storeIfAny: Store? = store // Declared as Cache.storeIfAny
		            return Cache(storeIfAny: storeIfAny)
		        }
		        let cache: Cache = __safeDI_cache()
		        @Sendable nonisolated func __safeDI_cache_() -> Cache {
		            let storeIfAny: Store? = nil // Declared as Cache.storeIfAny
		            return Cache(storeIfAny: storeIfAny)
		        }
		        @Sendable nonisolated func __safeDI_sessionBuilder() -> Session {
		            let cache: Cache = __safeDI_cache_()
		            let store = Store(cache: cache)
		            return Session(store: store, cache: cache)
		        }
		        let sessionBuilder = SendableInstantiator<Session>(__safeDI_sessionBuilder)
		        self.init(cache: cache, sessionBuilder: sessionBuilder, store: store)
		    }
		}
		""")
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsRenameOnlyIfAvailableToNilInSendableBuilder_whenSessionStoreAndCacheAreDeclaredInAnotherModule(integration: MultiModuleIntegration) async throws {
		// As above, with `Session`, `Store` and `Cache` declared in `Feature`, beneath the root's module: the root's module
		// lays out the whole tree, so the `@Sendable` function of `Session`'s `cache` reads `nil` under both integrations.
		let files = Self.renameInSendableBuilderFixtureFiles(rootDeclarations: [
			"@Instantiated let cache: Cache",
			"@Instantiated let sessionBuilder: SendableInstantiator<Session>",
			"@Instantiated let store: Store",
		])
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [try #require(files["Session.swift"]), try #require(files["Store.swift"]), try #require(files["Cache.swift"])]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [try "import Feature\n\n" + #require(files["Root.swift"])], dependencies: ["Feature"]),
			],
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == [
			integration == .moduleInfo ? "App.swift" : "Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        let store = Store(cache: nil)
			        func __safeDI_cache() -> Cache {
			            let storeIfAny: Store? = store // Declared as Cache.storeIfAny
			            return Cache(storeIfAny: storeIfAny)
			        }
			        let cache: Cache = __safeDI_cache()
			        @Sendable nonisolated func __safeDI_cache_() -> Cache {
			            let storeIfAny: Store? = nil // Declared as Cache.storeIfAny
			            return Cache(storeIfAny: storeIfAny)
			        }
			        @Sendable nonisolated func __safeDI_sessionBuilder() -> Session {
			            let cache: Cache = __safeDI_cache_()
			            let store = Store(cache: cache)
			            return Session(store: store, cache: cache)
			        }
			        let sessionBuilder = SendableInstantiator<Session>(__safeDI_sessionBuilder)
			        self.init(cache: cache, sessionBuilder: sessionBuilder, store: store)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameOnlyIfAvailableToNilInSendableBuilder_whenBuilderDeclaresFulfillingLabelAfterReader() async throws {
		// The first test's graph with `Root` generating a mock: its mock reads `nil` in the `@Sendable` function of
		// `Session`'s `cache`, as production does.
		var files = Self.renameInSendableBuilderFixtureFiles(rootDeclarations: [
			"@Instantiated let cache: Cache",
			"@Instantiated let sessionBuilder: SendableInstantiator<Session>",
			"@Instantiated let store: Store",
		])
		files["Root.swift"] = try #require(files["Root.swift"]?.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)"))
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: ((Cache?) -> Store)? = nil,
		            cache: ((Store?) -> Cache)? = nil,
		            sessionBuilder: Session.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                cache: cache,
		                sessionBuilder: sessionBuilder
		            )
		        }

		        var store: ((Cache?) -> Store)? { __safeDI_storage.store }
		        var cache: ((Store?) -> Cache)? { __safeDI_storage.cache }
		        var sessionBuilder: Session.SafeDIMockConfiguration { __safeDI_storage.sessionBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: ((Cache?) -> Store)?,
		                cache: ((Store?) -> Cache)?,
		                sessionBuilder: Session.SafeDIMockConfiguration
		            ) {
		                self.store = store
		                self.cache = cache
		                self.sessionBuilder = sessionBuilder
		            }

		            let store: ((Cache?) -> Store)?
		            let cache: ((Store?) -> Cache)?
		            let sessionBuilder: Session.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let store = if let safeDIBuilder = safeDIOverrides.store { safeDIBuilder(nil) } else { Store(cache: nil) }
		        func __safeDI_cache(safeDIOverrides: ((Store?) -> Cache)?) -> Cache {
		            let storeIfAny: Store? = store // Declared as Cache.storeIfAny
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(storeIfAny) } else { Cache(storeIfAny: storeIfAny) }
		        }
		        let cache: Cache = __safeDI_cache(safeDIOverrides: safeDIOverrides.cache)
		        let __safeDI_sessionBuilder__overrides = safeDIOverrides.sessionBuilder
		        @Sendable nonisolated func __safeDI_cache_(safeDIOverrides: ((Store?) -> Cache)?) -> Cache {
		            let storeIfAny: Store? = nil // Declared as Cache.storeIfAny
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(storeIfAny) } else { Cache(storeIfAny: storeIfAny) }
		        }
		        @Sendable nonisolated func __safeDI_sessionBuilder() -> Session {
		            let cache: Cache = __safeDI_cache_(safeDIOverrides: __safeDI_sessionBuilder__overrides.cache)
		            let store = if let safeDIBuilder = __safeDI_sessionBuilder__overrides.store { safeDIBuilder(cache) } else { Store(cache: cache) }
		            return if let safeDIBuilder = __safeDI_sessionBuilder__overrides.safeDIBuilder { safeDIBuilder(store, cache) } else { Session(store: store, cache: cache) }
		        }
		        let sessionBuilder = SendableInstantiator<Session>(__safeDI_sessionBuilder)
		        return Root(cache: cache, sessionBuilder: sessionBuilder, store: store)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRenameInLazyLoopReadsLabelOfFunctionAroundIt() async throws {
		// `Reader`'s function sits inside `Hub`'s, which takes `leaf`: Root's `leaf` on the first lap, and on the second lap,
		// inside `Opener`'s `hub`, the instance of `Opener`'s lazy `leaf`. The rename reads the instance through `Hub`'s parameter,
		// which takes the wrapper: Root's value wrapped on the first lap, `Opener`'s lazy `leaf` on the second.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.lazyLoopRenameFixture(rootAttributes: "isRoot: true", rootHoldsLeaf: true, readerReceive: #"@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let currentLeaf: Leaf"#), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let leaf = Leaf()
		        func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf)
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
		            let opener: Opener = __safeDI_opener()
		            let currentLeaf: Leaf = leaf.instance // Declared as Reader.currentLeaf
		            return Reader(opener: opener, currentLeaf: currentLeaf)
		        }
		        func __safeDI_opener() -> Opener {
		            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
		            let hub: Hub = __safeDI_hub(leaf: leaf)
		            return Opener(leaf: leaf, hub: hub)
		        }
		        func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf> { leaf })
		        self.init(hub: hub, leaf: leaf)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRenameOnlyIfAvailableInLazyLoopReadsLabelOfFunctionAroundIt() async throws {
		// As above, with the rename only if available and nothing above the loop declaring `leaf`: `Hub`'s function takes
		// the optional wrapper, `nil` on the first lap and `Opener`'s lazy `leaf` on the second.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.lazyLoopRenameFixture(rootAttributes: "isRoot: true", rootHoldsLeaf: false, readerReceive: #"@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let currentLeaf: Leaf?"#), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_hub(leaf: LazilyInstantiated<Leaf?>) -> Hub {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf)
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf?>) -> Reader {
		            let opener: Opener = __safeDI_opener()
		            let currentLeaf: Leaf? = leaf.instance // Declared as Reader.currentLeaf
		            return Reader(opener: opener, currentLeaf: currentLeaf)
		        }
		        func __safeDI_opener() -> Opener {
		            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
		            let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { leaf.instance })
		            return Opener(leaf: leaf, hub: hub)
		        }
		        func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { nil })
		        self.init(hub: hub)
		    }
		}
		"""])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRoot_whenRenameInLazyLoopReadsLabelOfFunctionAroundIt() async throws {
		// The first test's loop under a seam's own root: the seam's layout files the rename's label as a production root's does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.lazyLoopRenameFixture(rootAttributes: "generateDependencyTree: true", rootHoldsLeaf: true, readerReceive: #"@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let currentLeaf: Leaf"#), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public convenience init() {
		        let leaf = Leaf()
		        @inline(never) func __safeDI_hub(leaf: LazilyInstantiated<Leaf>) -> Hub {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf)
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        @inline(never) func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
		            let opener: Opener = __safeDI_opener()
		            let currentLeaf: Leaf = leaf.instance // Declared as Reader.currentLeaf
		            return Reader(opener: opener, currentLeaf: currentLeaf)
		        }
		        @inline(never) func __safeDI_opener() -> Opener {
		            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
		            let hub: Hub = __safeDI_hub(leaf: leaf)
		            return Opener(leaf: leaf, hub: hub)
		        }
		        @inline(never) func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf> { leaf })
		        self.init(hub: hub, leaf: leaf)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_CBF29CE484222325 {}
		}
		"""])
		#expect(reports.map(\.refusal) == [nil, nil])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The loop `Hub` -> `Reader` -> `Opener` -> `Hub` under `Root` (with `rootAttributes`), where `Reader` reads `leaf`
	/// through `readerReceive` and `Opener` declares `leaf: LazilyInstantiated<Leaf>`; `Root` declares `leaf: Leaf` where
	/// `rootHoldsLeaf`.
	private static func lazyLoopRenameFixture(rootAttributes: String, rootHoldsLeaf: Bool, readerReceive: String) -> [String] {
		[
			"""
			@Instantiable(\(rootAttributes))
			public final class Root: Instantiable {
			    public init(hub: Hub\(rootHoldsLeaf ? ", leaf: Leaf" : "")) {
			        self.hub = hub
			\(rootHoldsLeaf ? "        self.leaf = leaf\n" : "")    }
			    @Instantiated let hub: Hub
			\(rootHoldsLeaf ? "    @Instantiated let leaf: Leaf\n" : "")}
			""",
			"""
			@Instantiable
			public final class Hub: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>) {
			        self.readerBuilder = readerBuilder
			    }
			    @Instantiated let readerBuilder: Instantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(opener: Opener, currentLeaf: Leaf\(readerReceive.hasSuffix("?") ? "?" : "")) {
			        self.opener = opener
			        self.currentLeaf = currentLeaf
			    }
			    @Instantiated let opener: Opener
			    \(readerReceive)
			}
			""",
			"""
			@Instantiable
			public final class Opener: Instantiable {
			    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) {
			        self.leaf = leaf
			        self.hub = hub
			    }
			    @Instantiated let leaf: LazilyInstantiated<Leaf>
			    @Instantiated let hub: Hub
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	/// The fixture of `generate_bindsRenameOnlyIfAvailableToNilInSendableBuilder_whenBuilderDeclaresFulfillingLabelAfterReader`: `Root` declares
	/// `rootDeclarations`, which build `Cache`, `Store` and, in a `@Sendable` builder, `Session`; the three are
	/// `Sendable`. `Session` builds `cache`
	/// before `store`, since `Store` receives `cache` only if available, and `Cache` renames `store` only if available.
	private static func renameInSendableBuilderFixtureFiles(rootDeclarations: [String]) -> [String: String] {
		[
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: rootDeclarations),
			"Session.swift": seamFixtureType(named: "Session", isFinalClass: true, declarations: ["@Instantiated let store: Store", "@Instantiated let cache: Cache"], conformances: ", Sendable"),
			"Store.swift": seamFixtureType(named: "Store", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let cache: Cache?"], conformances: ", Sendable"),
			"Cache.swift": seamFixtureType(named: "Cache", isFinalClass: true, declarations: [#"@Received(fulfilledByDependencyNamed: "store", ofType: Store.self, onlyIfAvailable: true) let storeIfAny: Store?"#], conformances: ", Sendable"),
		]
	}

	/// The output of `body` and what node records report of each root it generates, laid out as a build lays it out.
	private static func observingRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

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

	/// Expects node records to lay out `fixtureFiles` as `nodeRecordsFiles`, one function where the tree, which `treeFiles`
	/// holds as 2.4.5 generates it, writes one per call, and to build the values the tree's code builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesOfOneFunction(
		fixtureFiles: [String: String],
		nodeRecordsFiles: [String: String],
		treeFiles: [String: String],
		probes: [DifferentialValueProbe] = [DifferentialValueProbe("Root()")],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let generatedFiles = output.generatedFiles ?? [:]
		#expect(generatedFiles.filter { nodeRecordsFiles.keys.contains($0.key) } == nodeRecordsFiles, sourceLocation: sourceLocation)
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true], sourceLocation: sourceLocation)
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
