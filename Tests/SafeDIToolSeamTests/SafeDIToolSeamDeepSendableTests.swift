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

/// A hole beneath more `@Sendable` functions, or more builder functions, than a concurrency thread's stack could recurse
/// over. The seam's enum has one level per function, and tests run on such threads, half a megabyte on Apple platforms, where a debug
/// build spends kilobytes of stack on a level of a recursive walk.
struct SafeDIToolSeamDeepSendableTests: ~Copyable {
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
	mutating func run_nestsSendableEnumOneLevelPerCarrier_whenHoleIsBeneathTwoHundredSendableInstantiators() async throws {
		let carrierCount = 200
		var files = [
			"public protocol Gadget: Sendable {}",
			Self.carrier(named: "Host", isSeam: true, holding: "L0"),
			seamFixtureType(named: "L\(carrierCount)", declarations: ["@Instantiated let held: SendableLazilyInstantiated<any Gadget>"], conformances: ", @unchecked Sendable"),
		]
		files += (0..<carrierCount).map { Self.carrier(named: "L\($0)", isSeam: false, holding: "L\($0 + 1)") }
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: SafeDIToolSeamBuilderParameterTests.modules(feature: files, app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
			]),
			integration: .moduleInfo,
			// The time the compiler takes for nested builder functions grows exponentially with their depth.
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)

		// One read of a `carried_Sendable` member for each `@Sendable` function on the path but the wrapper's own, whose member
		// is `held`, each handed to the function that reads it. A carried level is the carrier's `let` child, so it is read without a call.
		let generatedSeam = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
		let seamLines = generatedSeam.split(separator: "\n").map(String.init)
		#expect(seamLines.filter { $0.hasPrefix("    public init(") } == [
			"    public init(__safeDI_gadgetSendableBuilder: __safeDI_GadgetSendableCarrier<__safeDI_GadgetBuilt>) {",
		])
		#expect(seamLines.filter { $0.hasSuffix(".carried_Sendable)") }.count == carrierCount + 1)
		#expect(seamLines.filter { $0.hasSuffix("{ up.held() }") }.count == 1)
		// One level function for the root carrier and one for each level's carrier, each returning its level's carrier; the
		// fill of `held`, which returns the gadget, is no level function.
		let generatedFill = try #require(output.modules["App"]?.generatedFiles["App.swift"])
		#expect(generatedFill.split(separator: "\n").filter { $0.contains("@Sendable nonisolated func __safeDI_") && $0.contains("Carrier") && $0.hasSuffix(".__safeDI_GadgetBuilt> {") }.count == carrierCount + 2)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesOneStructPerLevel_whenPlaceIsBeneathTwoHundredInstantiators(sendable: Bool) async throws {
		// The places fold the cases beneath each level over
		// a chain of two hundred nested builder functions, each a case level of the seam's enum: deeper than the 34 levels
		// at which a recursive fold of its in-line calls overflowed a concurrency thread's stack in a release build.
		let carrierCount = 200
		var files = [
			"public protocol Gadget: Sendable {}",
			Self.carrier(named: "Host", isSeam: true, holding: "L0", sendable: sendable),
			seamFixtureType(named: "L\(carrierCount)", declarations: ["@Instantiated let held: \(sendable ? "SendableLazilyInstantiated" : "LazilyInstantiated")<any Gadget>"], conformances: ", @unchecked Sendable"),
		]
		files += (0..<carrierCount).map { Self.carrier(named: "L\($0)", isSeam: false, holding: "L\($0 + 1)", sendable: sendable) }
		let modules = SafeDIToolSeamBuilderParameterTests.modules(feature: files, app: [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: []),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
		])
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: modules,
			integration: .moduleInfo,
			// The time the compiler takes for nested builder functions grows exponentially with their depth.
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": Self.libraryCode(carrierCount: carrierCount, sendable: sendable)])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": Self.appCode(carrierCount: carrierCount, sendable: sendable)])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The function that builds `L<level>`, or that hands on its level.
	private static func carriedFunction(_ level: Int, suffix: String = "") -> String {
		switch level {
		case 0: "__safeDI_carried\(suffix)"
		case 1: "__safeDI_carried\(suffix)_"
		default: "__safeDI_carried\(suffix)_\(level + 1)"
		}
	}

	/// The marker by whose name `App` checks that `Host`’s generated code is compiled, which holds a hash of its signature.
	private static func marker(sendable: Bool) -> String {
		sendable ? "__safeDI_Host_1CF35C11311C1E89" : "__safeDI_Host_D5A625F6CA636AD7"
	}

	/// What SafeDI writes for `Feature`: `Host` builds `L0`, and each `L<level>` the next, through a builder of its own, down to
	/// `L<carrierCount>`, which holds the place.
	private static func libraryCode(carrierCount: Int, sendable: Bool) -> String {
		let structName = sendable ? "__safeDI_GadgetSendableCarrier" : "__safeDI_GadgetCarrier"
		let builderName = sendable ? "__safeDI_gadgetSendableBuilder" : "__safeDI_gadgetBuilder"
		let member = sendable ? "carried_Sendable" : "carried"
		let instantiator = sendable ? "SendableInstantiator" : "Instantiator"
		let structs = [("", "_L0")] + (0..<carrierCount).map { ("_L\($0)", "_L\($0 + 1)") }
		let structCode = structs.map { name, next in
			"""
			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class \(structName)\(name)<__safeDI_Built>\(sendable ? ": Sendable" : "") {
			        public let \(member): \(structName)\(next)<__safeDI_Built>

			        public init(\(member): \(structName)\(next)<__safeDI_Built>) {
			            self.\(member) = \(member)
			        }
			    }


			"""
		}.joined()
		let function = sendable ? "@inline(never) @Sendable nonisolated func" : "@inline(never) func"
		func functionCode(level: Int) -> String {
			"""
			        \(function) \(carriedFunction(level))(up: \(structName)_L\(level)<any Gadget>) -> L\(level) {
			            let carried = \(instantiator)<L\(level + 1)> {
			                \(carriedFunction(level + 1))(up: up.\(member))
			            }
			            return L\(level)(carried: carried)
			        }

			"""
		}
		return generatedFileHeader + """
		extension Host {
		    public typealias __safeDI_GadgetBuilt = any Gadget

		\(structCode)    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class \(structName)_L\(carrierCount)<__safeDI_Built>\(sendable ? ": Sendable" : "") {
		        public let held: \(sendable ? "@Sendable " : "")() -> __safeDI_Built

		        public init(held: @escaping \(sendable ? "@Sendable " : "")() -> __safeDI_Built) {
		            self.held = held
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(\(builderName): \(structName)<__safeDI_GadgetBuilt>) {
		\((1..<carrierCount).map(functionCode(level:)).joined())        \(function) \(carriedFunction(carrierCount))(up: \(structName)_L\(carrierCount)<any Gadget>) -> L\(carrierCount) {
		            let held = \(sendable ? "SendableLazilyInstantiated" : "LazilyInstantiated")<any Gadget> { up.held() }
		            return L\(carrierCount)(held: held)
		        }
		\(functionCode(level: 0))        let carried = \(instantiator)<L0> {
		            \(carriedFunction(0))(up: \(builderName).\(member))
		        }
		        self.init(carried: carried)
		    }
		}

		public typealias __safeDI_Feature_Host = Host

		extension Host {
		    public enum \(marker(sendable: sendable)) {}
		}
		"""
	}

	/// What SafeDI writes for `App`: one function for each level of `Host`’s place, down to the one that builds what fills it.
	private static func appCode(carrierCount: Int, sendable: Bool) -> String {
		let structName = sendable ? "__safeDI_Feature_Host.__safeDI_GadgetSendableCarrier" : "__safeDI_Feature_Host.__safeDI_GadgetCarrier"
		let builderName = sendable ? "__safeDI_gadgetSendableBuilder" : "__safeDI_gadgetBuilder"
		let suffix = sendable ? "_Sendable" : ""
		let function = sendable ? "@Sendable nonisolated func" : "func"
		let levels = (0..<carrierCount).map { level in
			"""
			        \(function) \(carriedFunction(level, suffix: suffix))() -> \(structName)_L\(level)<__safeDI_Feature_Host.__safeDI_GadgetBuilt> {
			            .init(carried\(suffix): \(carriedFunction(level + 1, suffix: suffix))())
			        }

			"""
		}.joined()
		return generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        \(function) \(builderName)() -> \(structName)<__safeDI_Feature_Host.__safeDI_GadgetBuilt> {
		            .init(carried\(suffix): \(carriedFunction(0, suffix: suffix))())
		        }
		\(levels)        \(function) \(carriedFunction(carrierCount, suffix: suffix))() -> \(structName)_L\(carrierCount)<__safeDI_Feature_Host.__safeDI_GadgetBuilt> {
		            .init(held: { __safeDI_held() })
		        }
		        \(function) __safeDI_held() -> DefaultGadget {
		            DefaultGadget()
		        }
		        func __safeDI_host() -> Host {
		            _ = Host.\(marker(sendable: sendable)).self\(SafeDIToolSeamBuilderParameterTests.pluginComment(.moduleInfo, seam: "Host"))
		            return Host(\(builderName): \(builderName)())
		        }
		        let host: Host = __safeDI_host()
		        self.init(host: host)
		    }
		}
		"""
	}

	private static func carrier(named name: String, isSeam: Bool, holding heldType: String, sendable: Bool = true) -> String {
		seamFixtureType(named: name, isSeam: isSeam, declarations: ["@Instantiated let carried: \(sendable ? "SendableInstantiator" : "Instantiator")<\(heldType)>"], conformances: ", @unchecked Sendable")
	}
}
