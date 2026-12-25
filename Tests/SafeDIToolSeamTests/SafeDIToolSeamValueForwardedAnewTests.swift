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

/// A loop of a library hands a label to each type it builds again, in the form the library itself receives. `Hub`, a library
/// `Room`, a library type, forwards `pass` and holds the place `guest` behind a `Sendable` form, which hands its fill no
/// value. The app's `LiveGuest` fills it, reads `pass` and builds `Door`, a library type that builds `Room` again with a new
/// `pass`. The library makes that call in code of its own and hands on the place as the app filled it, with the `pass` of
/// the round before.
struct SafeDIToolSeamValueForwardedAnewTests: ~Copyable {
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

	@Test(arguments: Loop.renamingInEveryOrder)
	mutating func generate_throwsDeclarationBoundOnPath_whenFillRenamesUnderItsLabelTheValueALibraryForwardsAnew(loop: Loop) async {
		let place = loop.place == .lazy ? "`guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`)" : "`guestBuilder: SendableErasedInstantiator<(), any Guest>` (`guestBuilder` of `liveGuest_GuestSendableBuilder`)"
		let remedy = loop.isOnlyIfAvailable
			? "Declare `@Received(onlyIfAvailable: true) let pass: Pass` on `Room`, so SafeDI hands it to the builder, or"
			: "Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let read = "\(fixtures["App"]!["LiveGuest.swift"]):\(loop.reversesGuest ? 10 : 11):5"
			return """
			\(read): error: `LiveGuest` receives `pass: Pass`, which `LiveGuest` declares on the path from the builder for `Room`’s \(place) to the call by which `LiveGuest` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LiveGuest`’s values. \(remedy) declare an @Instantiable type that fulfills `\(loop.place == .lazy ? "Guest" : "LiveGuest")` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(read): note: `LiveGuest` declares `pass: AnyPass\(loop.isOnlyIfAvailable ? "?" : "")` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	mutating func generate_throwsDeclarationBoundOnPath_whenTypeBetweenFillAndLibraryCallDeclaresTheLabel(integration: MultiModuleIntegration) async {
		// `LiveGuest` reads the round's `pass` and builds `Desk`, which makes a `pass` of its own and builds `Door`.
		let loop = Loop(place: .lazy, reader: .received, isOnlyIfAvailable: false, reversesRoom: false, reversesDoor: false, reversesGuest: false)
		let modules = [loop.feature, Self.module("App", [
			LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let desk: Desk", "@Received public let pass: Pass"]).source(reversed: false, isInOneModule: false, isSendable: true),
			Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door"]),
			Loop.root,
		], importing: ["Feature"])]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			func path(of file: String) -> String {
				switch integration {
				case .moduleInfo: fixtures["App"]![file]
				case .swiftPackagePlugin: NormalizedFilePath(fixtures["App"]!.compilerPath(of: file)).path
				}
			}
			return """
			\(path(of: "LiveGuest.swift")):11:5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Desk` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(path(of: "Desk.swift")):10:5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenFillOfAnotherPlaceDeclaresTheLabelAboveTheLibraryCall(isReversed: Bool) async {
		// `LiveGuest` only reads `pass`. `LiveHost`, the fill of the other place, makes one of its own and builds `Door`.
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Host: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration, "@Instantiated public let host: SendableLazilyInstantiated<any Host>"], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass"]),
				Self.fill("LiveHost", of: "Host", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door"], isReversed: isReversed),
				Loop.root,
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):9:5: error: `LiveGuest` receives `pass: Pass`, which `LiveHost` declares on the path from the builder for `Room`’s `host: SendableLazilyInstantiated<any Host>` (`host` of `hostSendableBuilder`) to the call by which `LiveHost` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LiveHost`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["LiveHost.swift"]):\(isReversed ? 11 : 10):5: note: `LiveHost` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenLibraryTypeAboveThePlacesOwnerForwardsTheValue(isReversed: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Received public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed),
				Self.type("Hall", isSeam: true, ["@Forwarded public let pass: Pass", "@Instantiated public let room: Room"], isReversed: isReversed),
				Self.doorOf("Hall"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", [Self.renamedPass, "@Instantiated public let door: Door"], isReversed: isReversed),
				Self.root(["@Instantiated let hallBuilder: Instantiator<Hall>"]),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 11 : 10):5: error: `LiveGuest` receives `pass: Pass`, which `LiveGuest` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `LiveGuest` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LiveGuest`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 11 : 10):5: note: `LiveGuest` declares `pass: AnyPass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenAppCallsTheLibraryTypeThatPassesThePlaceUp(isReversed: Bool) async {
		// `Root` builds `Door`, which forwards nothing itself and forwards `pass` to the `Room` it builds.
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", [Self.renamedPass, "@Instantiated public let door: Door"], isReversed: isReversed),
				Self.root(["@Instantiated let pass: Pass", "@Instantiated let door: Door"], isReversed: isReversed),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 11 : 10):5: error: `LiveGuest` receives `pass: Pass`, which `LiveGuest` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `LiveGuest` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LiveGuest`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 11 : 10):5: note: `LiveGuest` declares `pass: AnyPass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenTheLibraryCallItselfFillsThePlaceBesideTheDeclaration(isReversed: Bool) async {
		// `Door` of the module between fills `panel` of `Frame`, which makes a `pass` of its own around it.
		let modules = [
			Self.module("Base", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed),
				Self.type("Frame", isSeam: true, ["@Instantiated public let pass: Pass", "@Instantiated public let panel: SendableLazilyInstantiated<any Panel>"], isReversed: isReversed),
			]),
			Self.module("Feature", [
				"""
				@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Panel.self])
				public final class Door: Instantiable, Panel, @unchecked Sendable {
				    public init(roomBuilder: Instantiator<Room>) {
				        self.roomBuilder = roomBuilder
				    }

				    @Instantiated public let roomBuilder: Instantiator<Room>
				}
				""",
			], importing: ["Base"]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let frame: Frame"], isReversed: isReversed),
				Loop.root,
			], importing: ["Base", "Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 12 : 11):5: error: `LiveGuest` receives `pass: Pass`, which `Frame` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Frame` instantiates `Door` (`panel`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Frame`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Base` or a module it lists among its SafeDI dependencies.
			\(fixtures["Base"]!["Frame.swift"]):\(isReversed ? 9 : 8):5: note: `Frame` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenAppCallsThePlacesOwnerAgainBeneathTheDeclaration(isReversed: Bool) async {
		// `LiveAttic` makes a `pass` of its own and builds `Room`, whose fill `LiveHost` builds `Door`, where the library
		// forwards another.
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Host: AnyObject, Sendable {}",
				"public protocol Attic: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, [Loop.Place.lazy.declaration, "@Instantiated public let host: SendableLazilyInstantiated<any Host>", "@Instantiated(fulfilledByType: \"LiveAttic\") public let atticBuilder: SendableErasedInstantiator<(), any Attic>"], isReversed: isReversed),
				Self.type("Hall", isSeam: true, ["@Forwarded public let pass: Pass", "@Instantiated public let room: Room"], isReversed: isReversed),
				Self.doorOf("Hall"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass"]),
				Self.fill("LiveHost", of: "Host", ["@Instantiated public let door: Door"]),
				Self.fill("LiveAttic", of: "Attic", ["@Instantiated public let pass: Pass", "@Instantiated public let room: Room"], isReversed: isReversed),
				Self.root(["@Instantiated let pass: Pass", "@Instantiated let room: Room"], isReversed: isReversed),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):9:5: error: `LiveGuest` receives `pass: Pass`, which `LiveAttic` declares on the path from the builder for `Room`’s `atticBuilder: SendableErasedInstantiator<(), any Attic>` (`atticBuilder` of `liveAttic_AtticSendableBuilder`) to the call by which `LiveAttic` instantiates `Room` again (`room`), but that call passes the builder on as module `App` fills it, which cannot hand it `LiveAttic`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["LiveAttic.swift"]):\(isReversed ? 11 : 10):5: note: `LiveAttic` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenOnlyTheCallThatFillsThePlaceForwardsTheValueAnew(isReversed: Bool) async {
		// `Root` builds `Door`, which forwards `pass` to its `Room`. `Desk` makes a `pass` of its own and builds `Room` itself.
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"], isReversed: isReversed),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let roomBuilder: Instantiator<Room>"], isReversed: isReversed),
				Self.root(["@Instantiated let pass: Pass", "@Instantiated let door: Door"], isReversed: isReversed),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 11 : 10):5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Desk` instantiates `Room` again (`roomBuilder`), but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):\(isReversed ? 11 : 10):5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenLibraryForwardsTheValueAnewAboveAnotherPlaceBeneathTheFill(isReversed: Bool) async {
		// `LivePanel` builds `Door`, which forwards `pass` above `guest`, and `Desk`, which builds `Frame` again and with it
		// `LivePanel`.
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed),
				Self.type("Frame", isSeam: true, ["@Instantiated(fulfilledByType: \"LivePanel\") public let panelBuilder: SendableErasedInstantiator<(), any Panel>"]),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass"]),
				Self.fill("LivePanel", of: "Panel", ["@Instantiated public let desk: Desk", "@Instantiated public let door: Door"], isReversed: isReversed),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let frame: Frame"], isReversed: isReversed),
				Self.root(["@Instantiated let pass: Pass", "@Instantiated let frame: Frame"], isReversed: isReversed),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):9:5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Frame`’s `panelBuilder: SendableErasedInstantiator<(), any Panel>` (`panelBuilder` of `livePanel_PanelSendableBuilder`) to the call by which `Desk` instantiates `Frame` again (`frame`), but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Frame`, with `pass` declared on every route to `Frame`, so SafeDI hands it to the builder; receive it only if available on `Frame` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `LivePanel` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):\(isReversed ? 11 : 10):5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheAppsValueOn_whenLibraryTypeBeneathTheFillOnlyTakesTheValueFromTheApp(isReversed: Bool) async throws {
		// `Inner` receives `pass`, so `Frame` takes it from `LiveGuest` and declares none around `panel`.
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration], isReversed: isReversed),
				Self.type("Inner", ["@Received public let pass: Pass"]),
				Self.type("Frame", isSeam: true, ["@Instantiated public let inner: Inner", "@Instantiated public let panel: any Panel"], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let frame: Frame"]),
				Self.fill("LivePanel", of: "Panel", ["@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try #require(output.modules["App"]).generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_guestSendableBuilder(pass: Pass) -> Room.__safeDI_GuestSendableCarrier<any Guest> {
		            .init(guest: { __safeDI_guest(pass: pass) })
		        }
		        @Sendable nonisolated func __safeDI_guest(pass: Pass) -> LiveGuest {
		            let frame: Frame = __safeDI_frame(pass: pass)
		            return LiveGuest(pass: pass, frame: frame)
		        }
		        @Sendable nonisolated func __safeDI_frame(pass: Pass) -> Frame {
		            _ = Frame.__safeDI_Frame_D5D3F2639B623B67.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Frame(__safeDI_pass: pass, __safeDI_panelBuilder: __safeDI_panelBuilder(pass: pass))
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(pass: Pass) -> Frame.__safeDI_PanelCarrier<any Panel> {
		            .init(panel: { values_pass, values_inner in __safeDI_panel(pass: pass) })
		        }
		        @Sendable nonisolated func __safeDI_panel(pass: Pass) -> LivePanel {
		            let door: Door = __safeDI_door(pass: pass)
		            return LivePanel(door: door)
		        }
		        @Sendable nonisolated func __safeDI_door(pass: Pass) -> Door {
		            _ = Door.__safeDI_Door_9B80D706549DC906.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Door(__safeDI_guestSendableBuilder: __safeDI_guestSendableBuilder_(pass: pass))
		        }
		        @Sendable nonisolated func __safeDI_guestSendableBuilder_(pass: Pass) -> Door.__safeDI_GuestSendableCarrier<any Guest> {
		            .init(roomBuilder_Sendable: __safeDI_guestSendableBuilder(pass: pass))
		        }
		        func __safeDI_roomBuilder(pass: Pass) -> Room {
		            _ = Room.__safeDI_Room_0D6570F8D6867666.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Room(__safeDI_pass: pass, __safeDI_guestSendableBuilder: __safeDI_guestSendableBuilder(pass: pass))
		        }
		        let roomBuilder = Instantiator<Room> {
		            __safeDI_roomBuilder(pass: $0)
		        }
		        self.init(roomBuilder: roomBuilder)
		    }
		}
		"""])
	}

	/// `Desk` makes a `pass` of its own above two library types that each build `Room` again.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPathToEachLibraryCall_whenOneTypeDeclaresTheLabelAboveTwo(isReversed: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]),
				Self.doorOf("Room"),
				Self.type("Gate", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"]),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door", "@Instantiated public let gate: Gate"], isReversed: isReversed),
				Loop.root,
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):10:5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Desk` instantiates `Door` (`door`), which instantiates `Room` again and `Desk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Desk` instantiates `Gate` (`gate`), which instantiates `Room` again, but those calls pass the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):\(isReversed ? 13 : 11):5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `LiveGuest` fills both places of `Room`, and the way from either leads through `Desk`. The error names the place declared
	/// first for the two that share a fill.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPathFromTheFirstPlace_whenOneTypeFillsTwoPlaces(isReversed: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration, "@Instantiated public let host: SendableLazilyInstantiated<any Guest>"], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"]),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):10:5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for \(isReversed ? "`Room`’s `host: SendableLazilyInstantiated<any Guest>` (`host` of `guestSendableBuilder`)" : "`Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`)") to the call by which `Desk` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):10:5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `LeftDesk` and `RightDesk` build `Between`, which builds `Door`, and `LiveGuest` builds them in either order.
	@Test(arguments: DeclaringDesks.allCases, [false, true])
	mutating func generate_throwsDeclarationBoundOnPathForEachTypeThatDeclaresTheLabel_whenTypesShareTheOneThatBuildsTheLibrary(declaring: DeclaringDesks, isReversed: Bool) async {
		var app = [Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let left: LeftDesk", "@Instantiated public let right: RightDesk"], isReversed: isReversed)]
		for desk in ["LeftDesk", "RightDesk"] {
			var declarations = ["@Instantiated public let between: Between"]
			if declaring.names.contains(desk) {
				declarations.insert("@Instantiated public let pass: Pass", at: 0)
			}
			app.append(Self.type(desk, declarations))
		}
		app.append(Self.type("Between", ["@Instantiated public let door: Door"]))
		app.append(Loop.root)
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]),
				Self.doorOf("Room"),
			]),
			Self.module("App", app, importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			switch declaring {
			case .both:
				"""
				\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 13 : 11):5: error: `LiveGuest` receives `pass: Pass`, which `LeftDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Between` instantiates `Door` (`door`), which instantiates `Room` again and `RightDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Between` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LeftDesk`’s and `RightDesk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
				\(fixtures["App"]!["LeftDesk.swift"]):10:5: note: `LeftDesk` declares `pass: Pass` here.
				\(fixtures["App"]!["RightDesk.swift"]):10:5: note: `RightDesk` declares `pass: Pass` here.
				"""
			case .left:
				"""
				\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 13 : 11):5: error: `LiveGuest` receives `pass: Pass`, which `LeftDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Between` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `LeftDesk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
				\(fixtures["App"]!["LeftDesk.swift"]):10:5: note: `LeftDesk` declares `pass: Pass` here.
				"""
			case .right:
				"""
				\(fixtures["App"]!["LiveGuest.swift"]):\(isReversed ? 13 : 11):5: error: `LiveGuest` receives `pass: Pass`, which `RightDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Between` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `RightDesk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
				\(fixtures["App"]!["RightDesk.swift"]):10:5: note: `RightDesk` declares `pass: Pass` here.
				"""
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `LeftDesk` and `RightDesk` both build `Hub`, which builds `Door` and `Gate`. The error names each of the four, `Gate`
	/// beneath one of the types that declare the label alone.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPathForEachDeclarationAndEachCall_whenTwoTypesDeclareTheLabelAboveTwoLibraryCalls(isReversed: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]),
				Self.doorOf("Room"),
				Self.type("Gate", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"]),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let left: LeftDesk", "@Instantiated public let right: RightDesk"]),
				Self.type("LeftDesk", ["@Instantiated public let pass: Pass", "@Instantiated public let hub: Hub"], isReversed: isReversed),
				Self.type("RightDesk", ["@Instantiated public let pass: Pass", "@Instantiated public let hub: Hub"], isReversed: isReversed),
				Self.type("Hub", ["@Instantiated public let door: Door", "@Instantiated public let gate: Gate"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):11:5: error: `LiveGuest` receives `pass: Pass`, which `LeftDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Hub` instantiates `Door` (`door`), which instantiates `Room` again, `LeftDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Hub` instantiates `Gate` (`gate`), which instantiates `Room` again, and `RightDesk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Hub` instantiates `Door` (`door`), which instantiates `Room` again, but those calls pass the builder on as module `App` fills it, which cannot hand it `LeftDesk`’s and `RightDesk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["LeftDesk.swift"]):\(isReversed ? 11 : 10):5: note: `LeftDesk` declares `pass: Pass` here.
			\(fixtures["App"]!["RightDesk.swift"]):\(isReversed ? 11 : 10):5: note: `RightDesk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `LiveGuest` and `LiveHost` fill a place of `Room` each, and the way from either leads through `Desk`. The error of each
	/// names its own place.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPathFromItsOwnPlace_whenTwoTypesFillAPlaceEach(isReversed: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Host: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration, "@Instantiated public let host: SendableLazilyInstantiated<any Host>"], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"]),
				Self.fill("LiveHost", of: "Host", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"]),
				Self.type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):10:5: error: `LiveGuest` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Desk` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):10:5: note: `Desk` declares `pass: Pass` here.
			\(fixtures["App"]!["LiveHost.swift"]):10:5: error: `LiveHost` receives `pass: Pass`, which `Desk` declares on the path from the builder for `Room`’s `host: SendableLazilyInstantiated<any Host>` (`host` of `hostSendableBuilder`) to the call by which `Desk` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Desk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveHost`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Host` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["Desk.swift"]):10:5: note: `Desk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `LiveGuest` leads to `Door`, which builds `Room` again, through `RightDesk` and `LeftDesk`, which both declare the label,
	/// and `LeftDesk` calls `Annex` itself, which has only `Wing`'s place `host`. The nearest call beneath `LeftDesk` is that of
	/// `Annex`, and the nearest declaration above the one of `Door` is `RightDesk`'s, so the error of `guest` leaves out
	/// `LeftDesk`. The place `host` has another error, so `LeftDesk` is named only once `RightDesk` declares the label no more.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnPathForTheNearestDeclarationAlone_whenTheNearestCallBeneathTheOtherPassesOnAnotherPlace(rightDeclares: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Host: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration, "@Instantiated public let wing: Wing"]),
				Self.type("Wing", isSeam: true, ["@Instantiated public let pass: Pass", "@Instantiated public let annex: Annex"]),
				Self.type("Annex", isSeam: true, ["@Instantiated public let host: SendableLazilyInstantiated<any Host>"]),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let right: RightDesk", "@Instantiated public let left: LeftDesk"]),
				Self.fill("LiveHost", of: "Host", ["@Received public let pass: Pass"]),
				Self.type("RightDesk", (rightDeclares ? ["@Instantiated public let pass: Pass"] : []) + ["@Instantiated public let between: Between"]),
				Self.type("LeftDesk", ["@Instantiated public let pass: Pass", "@Instantiated public let between: Between", "@Instantiated public let annex: Annex"]),
				Self.type("Between", ["@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		let desk = rightDeclares ? "RightDesk" : "LeftDesk"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):11:5: error: `LiveGuest` receives `pass: Pass`, which `\(desk)` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Between` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `\(desk)`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["\(desk).swift"]):\(rightDeclares ? 10 : 11):5: note: `\(desk)` declares `pass: Pass` here.
			\(fixtures["App"]!["LiveHost.swift"]):9:5: error: `LiveHost` receives `pass: Pass`, which `Wing` builds where it calls `Annex`, but `Wing` passes the builder for `Annex`’s `host: SendableLazilyInstantiated<any Host>` (`host` of `hostSendableBuilder`) on from its own caller, which cannot hand it `Wing`’s values. Instantiate `pass` outside `Wing` and declare `@Received let pass: Pass` on `Wing`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Host` in module `Feature` or a module it lists among its SafeDI dependencies, so `Wing` fills the builder itself.
			\(fixtures["Feature"]!["Wing.swift"]):8:5: note: `Wing` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `LeftDesk` and `RightDesk` both build `Hub`, which builds twenty halls that each build a library type that builds `Room`
	/// again, all equally near. `LeftDesk` is named with each of these calls and `RightDesk` with that of the hall that `Hub`
	/// declares first, whatever the name of another root that builds one of the twenty halls.
	@Test(arguments: [nil, "Aa", "Zz"], [false, true])
	mutating func generate_throwsDeclarationBoundOnPathToTheCallDeclaredFirst_whenCallsAreEquallyNear(otherRoot: String?, isReversed: Bool) async {
		let numbers = 10..<30
		let modules = [
			Self.module("Feature", Loop.values + [
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]),
			] + numbers.map { Self.type("Gate\($0)", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"]) }),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let left: LeftDesk", "@Instantiated public let right: RightDesk"]),
				Self.type("LeftDesk", ["@Instantiated public let pass: Pass", "@Instantiated public let hub: Hub"]),
				Self.type("RightDesk", ["@Instantiated public let pass: Pass", "@Instantiated public let hub: Hub"]),
				Self.type("Hub", numbers.map { "@Instantiated public let hall\($0): Hall\($0)" }, isReversed: isReversed),
				Loop.root,
			] + numbers.map { Self.type("Hall\($0)", ["@Instantiated public let gate\($0): Gate\($0)"]) } + (otherRoot.map { [seamFixtureType(named: $0, isRoot: true, isFinalClass: true, declarations: ["@Instantiated let hall: Hall17"], conformances: ", @unchecked Sendable")] } ?? []), importing: ["Feature"]),
		]
		func clause(_ desk: String, _ number: Int) -> String {
			"`\(desk)` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `Hall\(number)` instantiates `Gate\(number)` (`gate\(number)`), which instantiates `Room` again"
		}
		let clauses = numbers.map { clause("LeftDesk", $0) }.joined(separator: ", ") + ", and " + clause("RightDesk", isReversed ? 29 : 10)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):11:5: error: `LiveGuest` receives `pass: Pass`, which \(clauses), but those calls pass the builder on as module `App` fills it, which cannot hand it `LeftDesk`’s and `RightDesk`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["App"]!["LeftDesk.swift"]):10:5: note: `LeftDesk` declares `pass: Pass` here.
			\(fixtures["App"]!["RightDesk.swift"]):10:5: note: `RightDesk` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Frame`, a library type beneath the app's fill, makes a `pass` around its own place `panel`, whose fill builds `Door`.
	/// It hands the value to the fill of a constant and none to that of a `Sendable` form.
	@Test(arguments: ["any Panel", "SendableLazilyInstantiated<any Panel>"], [false, true])
	mutating func generate_throwsDeclarationBoundOnPath_whenLibraryTypeBeneathTheFillDeclaresTheLabel(panel: String, isReversed: Bool) async {
		let modules = [
			Self.module("Feature", Loop.values + [
				"public protocol Panel: AnyObject, Sendable {}",
				Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]),
				Self.type("Frame", isSeam: true, ["@Instantiated public let pass: Pass", "@Instantiated public let panel: \(panel)"], isReversed: isReversed),
				Self.doorOf("Room"),
			]),
			Self.module("App", [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let frame: Frame"]),
				Self.fill("LivePanel", of: "Panel", ["@Instantiated public let door: Door"]),
				Loop.root,
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGuest.swift"]):10:5: error: `LiveGuest` receives `pass: Pass`, which `Frame` declares on the path from the builder for `Room`’s `guest: SendableLazilyInstantiated<any Guest>` (`guest` of `guestSendableBuilder`) to the call by which `LivePanel` instantiates `Door` (`door`), which instantiates `Room` again, but that call passes the builder on as module `App` fills it, which cannot hand it `Frame`’s values. Declare `@Received let pass: Pass` on `Room`, with `pass` declared on every route to `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `LiveGuest`, with `@Received(onlyIfAvailable: true) let pass: Pass?`; or declare an @Instantiable type that fulfills `Guest` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Frame.swift"]):\(isReversed ? 9 : 8):5: note: `Frame` declares `pass: Pass` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The values are wrong, as before the errors above, and no rule wants them so: the known issue tells whoever has libraries
	/// publish such a place as a function that the errors go with it.
	@Test(arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenNoTypeOfTheAppDeclaresTheValueTheLibraryForwardsAnew(place: Loop.Place, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		let modules = Loop(place: place, reader: .received, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed).modules
		var files = [URL]()
		defer { filesToDelete += files }
		try await withKnownIssue("From the second round on `LiveGuest` and `Door` hold the first round’s `pass`. Once a library publishes a place it passes up as a function of the values it forwards, they hold their own round’s, and the errors above go too.") {
			try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &files)
		} matching: { issue in
			"\(issue)".contains("The feature path builds other values than the known-right path")
		}
	}

	@Test(arguments: [Loop.Place.plainLazy, .plainBuilder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibraryHandsTheValueItForwardsAnewAtItsPlace(place: Loop.Place, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		let modules = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed).modules
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	@Test(arguments: [Loop.Place.lazy, .builder], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenAppItselfForwardsTheValueAnewBeneathTheRename(place: Loop.Place, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		// `Door` is the app's, so the app's code makes the call that builds `Room` again.
		let loop = Loop(place: place, reader: .renamed, isOnlyIfAvailable: false, reversesRoom: isReversed, reversesDoor: isReversed, reversesGuest: isReversed)
		let modules = [
			Self.module("Feature", Loop.values + [loop.room]),
			Self.module("App", [loop.guest, loop.door(isSeam: false), Loop.root], importing: ["Feature"]),
		]
		try await Self.expectSeamBuildsInlineValues(modules, probes: [Self.guestsOfTwoRounds(place)], filesToDelete: &filesToDelete)
	}

	/// The app is walked for each label the library forwards and hands no fill, once for all the types beneath the fill.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForDeclarationsInWorkThatGrowsWithTheTypesBeneathTheFill_whenLibraryForwardsAValueAnew() async throws {
		let loop = Loop(place: .lazy, reader: .received, isOnlyIfAvailable: false, reversesRoom: false, reversesDoor: false, reversesGuest: false)
		var steps = [Int]()
		for services in [10, 20, 40] {
			let modules = [loop.feature, Self.module("App", (0..<services).map { Self.type("Service\($0)", ($0 + 1..<min($0 + 3, services)).map { "@Instantiated public let service\($0): Service\($0)" }) } + [
				LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let service0: Service0", "@Instantiated public let door: Door", "@Received public let pass: Pass"]).source(reversed: false, isInOneModule: false, isSendable: true),
				Loop.root,
			], importing: ["Feature"])]
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(steps == [193, 343, 643])
	}

	/// `Room` reaches one place through each of its shelves, and the app fills it with one type, so what looking for the
	/// declarations of a value that `Room` forwards adds to a `Room` that receives it follows the fill's types, and a place adds
	/// one step for what its way forwards and two for the call it looks above.
	@Test(arguments: [5, 50])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksBeneathAFillOnce_whenManyPlacesThatShareItMissAValueTheLibraryForwardsAnew(typesInFill: Int) async throws {
		var addedByForwarding = [Int]()
		for places in [1, 10, 40] {
			var steps = [Int]()
			for forwards in [false, true] {
				var library = Loop.values
				library.append(Self.type("Corner", [Loop.Place.lazy.declaration]))
				library.append(Self.type("Room", isSeam: true, ["@\(forwards ? "Forwarded" : "Received") public let pass: Pass"] + (0..<places).map { "@Instantiated public let shelf\($0): Shelf\($0)" }))
				library.append(Self.doorOf("Room"))
				library += (0..<places).map { Self.type("Shelf\($0)", ["@Instantiated public let corner: Corner"]) }
				var guest = (0..<typesInFill).map { "@Instantiated public let service\($0): Service\($0)" }
				guest.append("@Instantiated public let door: Door")
				guest.append("@Received public let pass: Pass")
				var root = ["@Instantiated let roomBuilder: Instantiator<Room>"]
				if !forwards {
					root.insert("@Instantiated let pass: Pass", at: 0)
				}
				var app = (0..<typesInFill).map { Self.type("Service\($0)") }
				app.append(Self.fill("LiveGuest", of: "Guest", guest))
				app.append(Self.root(root))
				let modules = [Self.module("Feature", library), Self.module("App", app, importing: ["Feature"])]
				let work = GenerationWorkTotals()
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
				steps.append(work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount })
			}
			addedByForwarding.append(steps[1] - steps[0])
		}
		#expect(addedByForwarding == [4, 31, 121].map { 4 * typesInFill + $0 })
	}

	/// Which of the two types that build `Between` declare the label.
	enum DeclaringDesks: CaseIterable {
		case both
		case left
		case right

		var names: [String] {
			switch self {
			case .both: ["LeftDesk", "RightDesk"]
			case .left: ["LeftDesk"]
			case .right: ["RightDesk"]
			}
		}
	}

	/// What the app declares of the label that `Room` forwards anew.
	enum DeclaredLabel: CaseIterable {
		case nowhere
		/// By types beside the way to the library's calls.
		case besideEveryCall
	}

	/// The app's type for `Guest` leads through a chain of types to one call of a `Room` of its own for each place, so what the
	/// chain holds is no reason to walk it again for each of them.
	@Test(arguments: DeclaredLabel.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForDeclarationsInWorkThatGrowsWithTheTypesAlikeForAnyCountOfPlaces_whenEachPlaceIsBuiltAgainByACallOfItsOwn(declared: DeclaredLabel) async throws {
		// What five and ten more types add to the work that forwarding costs, for each count of places.
		var addedByMoreTypes = [[Int]]()
		for places in [5, 10, 20] {
			var ofPlaces = [Int]()
			for types in [5, 10, 20] {
				var steps = [Int]()
				for forwards in [false, true] {
					let work = GenerationWorkTotals()
					_ = try await GenerationWork.$observer.withValue(work.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: Self.chain(ofTypes: types, toCallsOfPlaces: places, forwards: forwards, declared: declared), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
					}
					steps.append(work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount })
				}
				ofPlaces.append(steps[1] - steps[0])
			}
			addedByMoreTypes.append([ofPlaces[1] - ofPlaces[0], ofPlaces[2] - ofPlaces[1]])
		}
		let addedByOneType = switch declared {
		case .nowhere: 4
		case .besideEveryCall: 11
		}
		#expect(addedByMoreTypes == Array(repeating: [5 * addedByOneType, 10 * addedByOneType], count: 3))
	}

	/// Where a chain of the app's types lies.
	enum Chain: CaseIterable {
		case aboveTheDeclarations
		case beneathTheDeclarations
	}

	/// The app's type for `Guest` leads through `desks` types that each declare the label to `calls` calls that build `Room`
	/// again, and every one of those is above every call. A type more in the chain is met by each walk once, so it costs the
	/// same whatever the counts of the others.
	@Test(arguments: Chain.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForDeclarationsInWorkThatGrowsWithTheTypesAlikeForAnyCountOfCallsAndDeclarations_whenEachDeclarationIsAboveEachCall(chain: Chain) async throws {
		// What five and ten more types add, for each count of declarations and of calls.
		var addedByMoreTypes = [[Int]]()
		for (desks, calls) in [(1, 5), (1, 10), (1, 20), (5, 5), (10, 5), (20, 5)] {
			var steps = [Int]()
			for types in [5, 10, 20] {
				let (step, isRefused) = try await stepsReadingFillTrees(Self.declarations(ofDesks: desks, aboveCalls: calls, chain: chain, ofTypes: types))
				#expect(isRefused)
				steps.append(step)
			}
			addedByMoreTypes.append([steps[1] - steps[0], steps[2] - steps[1]])
		}
		let addedByOneType = switch chain {
		case .aboveTheDeclarations: 78
		case .beneathTheDeclarations: 72
		}
		#expect(addedByMoreTypes == Array(repeating: [5 * addedByOneType, 10 * addedByOneType], count: 6))
	}

	/// How the ways of several types that declare the label run through the types above or beneath them.
	enum Ways: CaseIterable {
		/// Along one chain of types, which each way joins or leaves at a type of its own.
		case shareEndOfAChain
		/// Through layers of two types that each build both types of the next layer.
		case crossInLayersOfTwo
	}

	/// One more type costs the same for any count of declarations, and one more declaration the same for any count of types,
	/// though every type where a way joins or leaves the chain lies above or beneath declarations of its own.
	@Test(arguments: Chain.allCases, Ways.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForDeclarationsInWorkThatGrowsWithTheTypesAlikeForAnyCountOfDeclarations_whenWaysMeetAtDifferentTypes(chain: Chain, ways: Ways) async throws {
		var stepsByDesks = [[Int]]()
		for desks in [5, 10, 20] {
			var steps = [Int]()
			// The tests' own walk of every way doubles with each layer.
			for types in ways == .crossInLayersOfTwo ? [4, 8, 16] : [20, 40, 80] {
				let (step, isRefused) = try await stepsReadingFillTrees(Self.declarations(ofDesks: desks, chain: chain, ways: ways, ofTypes: types))
				#expect(isRefused)
				steps.append(step)
			}
			stepsByDesks.append(steps)
		}
		let expected = switch (chain, ways) {
		case (.beneathTheDeclarations, .shareEndOfAChain): [[2_610, 4_050, 6_930], [3_450, 4_890, 7_770], [5_130, 6_570, 9_450]]
		case (.beneathTheDeclarations, .crossInLayersOfTwo): [[1_686, 2_094, 2_910], [2_676, 3_084, 3_900], [4_656, 5_064, 5_880]]
		case (.aboveTheDeclarations, .shareEndOfAChain): [[2_754, 4_314, 7_434], [3_624, 5_184, 8_304], [5_364, 6_924, 10_044]]
		case (.aboveTheDeclarations, .crossInLayersOfTwo): [[1_734, 2_166, 3_030], [2_784, 3_216, 4_080], [4_884, 5_316, 6_180]]
		}
		#expect(stepsByDesks == expected)
	}

	/// Services in a chain each have the library build `Room` again. A type that declares the label lies above the first and one
	/// more than there are services above the last alone, so each service leads to another mix of calls than the next. One more
	/// service, with its call and its declaration, costs the same whatever the count of the others.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForDeclarationsInWorkThatGrowsWithTheTypes_whenCallsAndDeclarationsGrowWithTheTypesBetweenThem() async throws {
		var steps = [Int]()
		for services in [5, 10, 20] {
			let desks = (0...services).map { "Desk\($0)" }
			let app = [
				Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let top: Top"] + desks.map { "@Instantiated public let \($0.lowercased()): \($0)" }),
				Self.type("Top", ["@Instantiated public let pass: Pass", "@Instantiated public let service0: Service0"]),
				Loop.root,
			] + desks.map {
				Self.type($0, ["@Instantiated public let pass: Pass", "@Instantiated public let service\(services - 1): Service\(services - 1)"])
			} + (0..<services).map { index in
				Self.type("Service\(index)", ["@Instantiated public let door: Door"] + (index + 1 < services ? ["@Instantiated public let service\(index + 1): Service\(index + 1)"] : []))
			}
			let library = Loop.values + [Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]), Self.doorOf("Room")]
			let (step, isRefused) = try await stepsReadingFillTrees([Self.module("Feature", library), Self.module("App", app, importing: ["Feature"])])
			#expect(isRefused)
			steps.append(step)
		}
		#expect(steps == [2_046, 3_486, 6_366])
	}

	/// One type fills every place of `Room`'s shelves and leads through `Desk` to library calls that each build `Room` again,
	/// one or as many as there are places. An app in which `Desk` doesn't declare the label has its calls judged once and one
	/// that is refused six times, each time as the first is but for naming the declaration. Naming it costs the
	/// same whatever the count of the places, and follows the calls.
	///
	/// The steps without a declaration follow the library's files: each place there lists the declarations it leaves out, among
	/// them one for each other shelf, so a file grows with the square of the places, and each `Door` has a copy. The judge reads
	/// each entry once for a call. A library that listed once what several places leave out would remove the square.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_namesDeclarationInWorkThatGrowsWithPlacesAndCalls_whenOneTypeFillsThePlacesAboveIt() async throws {
		var stepsWithoutDeclaration = [[Int]]()
		var addedByDeclaration = [[Int]]()
		for growsCalls in [false, true] {
			var ofCounts = [Int]()
			var addedOfCounts = [Int]()
			for places in [5, 10, 20] {
				let doors = growsCalls ? places : 1
				let library = Loop.values + [
					Self.type("Corner", [Loop.Place.lazy.declaration]),
					Self.type("Room", isSeam: true, ["@Forwarded public let pass: Pass"] + (0..<places).map { "@Instantiated public let shelf\($0): Shelf\($0)" }),
				] + (0..<places).map { Self.type("Shelf\($0)", ["@Instantiated public let corner: Corner"]) }
					+ (0..<doors).map { Self.type("Door\($0)", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"]) }
				var steps = [Int]()
				for declares in [false, true] {
					let app = [
						Self.fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"]),
						Self.type("Desk", (declares ? ["@Instantiated public let pass: Pass"] : []) + (0..<doors).map { "@Instantiated public let door\($0): Door\($0)" }),
						Loop.root,
					]
					let (step, isRefused) = try await stepsReadingFillTrees([Self.module("Feature", library), Self.module("App", app, importing: ["Feature"])])
					#expect(isRefused == declares)
					steps.append(step)
				}
				ofCounts.append(steps[0])
				addedOfCounts.append(steps[1] - 6 * steps[0])
			}
			stepsWithoutDeclaration.append(ofCounts)
			addedByDeclaration.append(addedOfCounts)
		}
		#expect(stepsWithoutDeclaration == [[171, 346, 846], [556, 2_381, 12_931]])
		#expect(addedByDeclaration == [[120, 120, 120], [192, 282, 462]])
	}

	/// `Room` hands its place `guest` the app's `pass`, which it takes to be made at the first read, and `Annex` forwards a
	/// `pass` that its place `host` isn't handed. `Desk` declares the label above every call, but the type for `Guest` reads it
	/// from its place, so there is nothing to look for.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForNoDeclaration_whenPlaceIsHandedTheDeferredValueOfTheLabelBesideAPlaceThatIsNot() async throws {
		var addedByMoreTypes = [[Int]]()
		for calls in [5, 10, 20] {
			var steps = [Int]()
			for types in [5, 10, 20] {
				let (step, isRefused) = try await stepsReadingFillTrees(Self.handedDeferredValue(aboveCalls: calls, ofTypes: types))
				#expect(!isRefused)
				steps.append(step)
			}
			addedByMoreTypes.append([steps[1] - steps[0], steps[2] - steps[1]])
		}
		#expect(addedByMoreTypes == Array(repeating: [5 * 6, 10 * 6], count: 3))
	}

	// MARK: Fixtures

	/// The library's loop with the app's type in it, each of the three types with its properties in either order.
	struct Loop: CustomTestStringConvertible {
		enum Place {
			case lazy
			case builder
			case plainLazy
			case plainBuilder

			var declaration: String {
				switch self {
				case .lazy:
					"@Instantiated public let guest: SendableLazilyInstantiated<any Guest>"
				case .builder:
					"@Instantiated(fulfilledByType: \"LiveGuest\") public let guestBuilder: SendableErasedInstantiator<(), any Guest>"
				case .plainLazy:
					"@Instantiated public let guest: LazilyInstantiated<any Guest>"
				case .plainBuilder:
					"@Instantiated(fulfilledByType: \"LiveGuest\") public let guestBuilder: ErasedInstantiator<(), any Guest>"
				}
			}

			/// The expression that opens the place of a `Room`.
			var opening: String {
				switch self {
				case .lazy, .plainLazy:
					"guest.instance"
				case .builder, .plainBuilder:
					"guestBuilder.instantiate()"
				}
			}
		}

		enum Reader {
			/// `LiveGuest` receives `pass` as `Room` forwards it.
			case received
			/// `LiveGuest` renames it under the same label, as the wrapper `AnyPass`, and `Door` receives that.
			case renamed
		}

		let place: Place
		let reader: Reader
		let isOnlyIfAvailable: Bool
		let reversesRoom: Bool
		let reversesDoor: Bool
		let reversesGuest: Bool

		static var renamingInEveryOrder: [Loop] {
			[Place.lazy, .builder].flatMap { place in
				[false, true].flatMap { isOnlyIfAvailable in
					(0..<8).map { order in
						Loop(place: place, reader: .renamed, isOnlyIfAvailable: isOnlyIfAvailable, reversesRoom: order & 1 != 0, reversesDoor: order & 2 != 0, reversesGuest: order & 4 != 0)
					}
				}
			}
		}

		var testDescription: String {
			"\(place), \(reader)\(isOnlyIfAvailable ? ", only if available" : "")\(reversesRoom ? ", Room reversed" : "")\(reversesDoor ? ", Door reversed" : "")\(reversesGuest ? ", LiveGuest reversed" : "")"
		}

		var modules: [ModuleFixture] {
			[feature, SafeDIToolSeamValueForwardedAnewTests.module("App", [guest, Loop.root], importing: ["Feature"])]
		}

		var feature: ModuleFixture {
			SafeDIToolSeamValueForwardedAnewTests.module("Feature", Loop.values + [room, door(isSeam: true)])
		}

		var room: String {
			SafeDIToolSeamValueForwardedAnewTests.type("Room", isSeam: true, ["@Forwarded public let pass: Pass", place.declaration], isReversed: reversesRoom)
		}

		func door(isSeam: Bool) -> String {
			let type = reader == .renamed ? "AnyPass" : "Pass"
			return SafeDIToolSeamValueForwardedAnewTests.type("Door", isSeam: isSeam, [
				"@Instantiated public let roomBuilder: Instantiator<Room>",
				isOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let pass: \(type)?" : "@Received public let pass: \(type)",
			], isReversed: reversesDoor)
		}

		var guest: String {
			let pass = switch reader {
			case .received:
				isOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let pass: Pass?" : "@Received public let pass: Pass"
			case .renamed:
				"@Received(fulfilledByDependencyNamed: \"pass\", ofType: Pass.self, erasedToConcreteExistential: true\(isOnlyIfAvailable ? ", onlyIfAvailable: true" : "")) public let pass: AnyPass\(isOnlyIfAvailable ? "?" : "")"
			}
			return LibraryAppType("LiveGuest", .fulfilling("Guest"), ["@Instantiated public let door: Door", pass]).source(reversed: reversesGuest, isInOneModule: false, isSendable: true)
		}

		static let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable")

		static let values = [
			"public protocol Guest: AnyObject, Sendable {}",
			"""
			public final class AnyPass: @unchecked Sendable {
			    public init(_ value: Pass) {
			        self.value = value
			    }

			    public let value: Pass
			}
			""",
			SafeDIToolSeamValueForwardedAnewTests.type("Pass"),
		]
	}

	/// Whether the guests of two rounds of the loop hold the `pass` of their own round.
	private static func guestsOfTwoRounds(_ place: Loop.Place) -> DifferentialValueProbe {
		DifferentialValueProbe("""
		{ () -> [Bool] in
			let firstRoom = Root().roomBuilder.instantiate(Pass())
			let firstGuest = firstRoom.\(place.opening) as! LiveGuest
			let secondRoom = firstGuest.door.roomBuilder.instantiate(Pass())
			let secondGuest = secondRoom.\(place.opening) as! LiveGuest
			func instance(_ pass: Any) -> Pass? { (pass as? AnyPass)?.value ?? pass as? Pass }
			return [instance(firstGuest.pass) === firstRoom.pass, instance(secondGuest.pass) === secondRoom.pass, instance(secondGuest.door.pass) === secondRoom.pass]
		}()
		""")
	}

	private static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = [], isReversed: Bool = false) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", @unchecked Sendable")
	}

	private static func root(_ declarations: [String], isReversed: Bool = false) -> String {
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", @unchecked Sendable")
	}

	private static func fill(_ name: String, of place: String, _ declarations: [String], isReversed: Bool = false) -> String {
		LibraryAppType(name, .fulfilling(place), declarations).source(reversed: isReversed, isInOneModule: false, isSendable: true)
	}

	/// The library type that builds `room` again and reads nothing.
	private static func doorOf(_ room: String) -> String {
		type("Door", isSeam: true, ["@Instantiated public let \(room.lowercased())Builder: Instantiator<\(room)>"])
	}

	/// A library whose `Hall` builds `places` types with a place each, and an app whose types for the places share a chain of
	/// `types` types, the last of which has the library build each of the places again.
	private static func chain(ofTypes types: Int, toCallsOfPlaces places: Int, forwards: Bool, declared: DeclaredLabel) -> [ModuleFixture] {
		var library = Array(Loop.values.dropFirst())
		var app = [root((forwards ? [] : ["@Instantiated let pass: Pass"]) + ["@Instantiated let hall: Hall"])]
		for place in 0..<places {
			library.append("public protocol Guest\(place): AnyObject, Sendable {}")
			library.append(type("Room\(place)", isSeam: true, ["@\(forwards ? "Forwarded" : "Received") public let pass: Pass", "@Instantiated public let guest\(place): SendableLazilyInstantiated<any Guest\(place)>"]))
			library.append(type("Door\(place)", isSeam: true, ["@Instantiated public let room\(place)Builder: Instantiator<Room\(place)>"]))
			app.append(fill("LiveGuest\(place)", of: "Guest\(place)", ["@Instantiated public let service0: Service0", "@Received public let pass: Pass"]))
		}
		library.append(type("Hall", isSeam: true, (0..<places).map { "@Instantiated public let room\($0)Builder: Instantiator<Room\($0)>" }))
		for index in 0..<types {
			var declarations = [String]()
			if index + 1 < types {
				declarations.append("@Instantiated public let service\(index + 1): Service\(index + 1)")
			} else {
				declarations += (0..<places).map { "@Instantiated public let door\($0): Door\($0)" }
			}
			switch declared {
			case .nowhere:
				break
			case .besideEveryCall:
				declarations.append("@Instantiated public let aside\(index): Aside\(index)")
				app.append(type("Aside\(index)", ["@Instantiated public let pass: Pass"]))
			}
			app.append(type("Service\(index)", declarations))
		}
		return [module("Feature", library), module("App", app, importing: ["Feature"])]
	}

	/// A library whose `Door` types build `Room` again, and an app whose type for `Guest` leads to each of `desks` types that
	/// declare `pass`, each of which leads to all `calls` library types. A chain of `types` types lies on every way, above or
	/// beneath the declarations.
	private static func declarations(ofDesks desks: Int, aboveCalls calls: Int, chain: Chain, ofTypes types: Int) -> [ModuleFixture] {
		let allDesks = (0..<desks).map { "@Instantiated public let desk\($0): Desk\($0)" }
		let allDoors = (0..<calls).map { "@Instantiated public let door\($0): Door\($0)" }
		let (guest, desk, endOfChain) = switch chain {
		case .aboveTheDeclarations:
			(["@Instantiated public let service0: Service0"], "@Instantiated public let hub: Hub", allDesks)
		case .beneathTheDeclarations:
			(allDesks, "@Instantiated public let service0: Service0", ["@Instantiated public let hub: Hub"])
		}
		var app = [
			fill("LiveGuest", of: "Guest", guest + ["@Received public let pass: Pass"]),
			type("Hub", allDoors),
			Loop.root,
		]
		app += (0..<desks).map { type("Desk\($0)", ["@Instantiated public let pass: Pass", desk]) }
		app += Self.chain(ofTypes: types, endingIn: endOfChain)
		var library = Loop.values
		library.append(type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]))
		library += (0..<calls).map { type("Door\($0)", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"]) }
		return [module("Feature", library), module("App", app, importing: ["Feature"])]
	}

	/// A library whose `Room` reads `pass` only within a lazy `Frame`, so takes it unmade, and an app whose type for `Guest`
	/// leads through `Desk`, which declares `pass`, and a chain of `types` types to `calls` library types that build `Room`
	/// again.
	private static func handedDeferredValue(aboveCalls calls: Int, ofTypes types: Int) -> [ModuleFixture] {
		let host = "@Instantiated public let host: SendableLazilyInstantiated<any Host>"
		var library = Loop.values
		library.append("public protocol Host: AnyObject, Sendable {}")
		library.append(type("Frame", ["@Received public let pass: Pass"]))
		library.append(type("Annex", isSeam: true, ["@Forwarded public let pass: Pass", host]))
		library.append(type("Room", isSeam: true, ["@Instantiated public let frame: LazilyInstantiated<Frame>", "@Instantiated public let guest: any Guest", "@Instantiated public let annexBuilder: Instantiator<Annex>"]))
		library += (0..<calls).map { type("Door\($0)", isSeam: true, ["@Instantiated public let roomBuilder: Instantiator<Room>"]) }
		var app = [
			fill("LiveGuest", of: "Guest", ["@Received public let pass: Pass", "@Instantiated public let desk: Desk"]),
			fill("LiveHost", of: "Host", []),
			type("Desk", ["@Instantiated public let pass: Pass", "@Instantiated public let service0: Service0"]),
			root(["@Instantiated let pass: Pass", "@Instantiated let roomBuilder: Instantiator<Room>"]),
		]
		app += chain(ofTypes: types, endingIn: (0..<calls).map { "@Instantiated public let door\($0): Door\($0)" })
		return [module("Feature", library), module("App", app, importing: ["Feature"])]
	}

	/// A library whose `Door` builds `Room` again, and an app whose type for `Guest` leads to it through `desks` types that
	/// declare `pass`, with `types` types above or beneath those.
	private static func declarations(ofDesks desks: Int, chain: Chain, ways: Ways, ofTypes types: Int) -> [ModuleFixture] {
		func services(_ indices: some Sequence<Int>) -> [String] {
			indices.map { "@Instantiated public let service\($0): Service\($0)" }
		}
		let allDesks = (0..<desks).map { "@Instantiated public let desk\($0): Desk\($0)" }
		let door = ["@Instantiated public let door: Door"]
		let (guest, end) = switch chain {
		case .aboveTheDeclarations: (services(ways == .shareEndOfAChain ? 0..<1 : 0..<2), ways == .shareEndOfAChain ? [] : allDesks)
		case .beneathTheDeclarations: (allDesks, door)
		}
		var app = [fill("LiveGuest", of: "Guest", guest + ["@Received public let pass: Pass"]), Loop.root]
		app += (0..<desks).map { index in
			let desk = switch chain {
			case .aboveTheDeclarations: door
			case .beneathTheDeclarations: services(ways == .shareEndOfAChain ? index..<index + 1 : 0..<2)
			}
			return type("Desk\(index)", ["@Instantiated public let pass: Pass"] + desk)
		}
		app += (0..<types).map { index in
			switch ways {
			case .shareEndOfAChain:
				let desk = chain == .aboveTheDeclarations ? allDesks.dropFirst(max(0, index + desks - types)).prefix(index + desks < types ? 0 : 1) : []
				return type("Service\(index)", (index + 1 < types ? services(index + 1..<index + 2) : end) + desk)
			case .crossInLayersOfTwo:
				let next = (index / 2 + 1) * 2
				return type("Service\(index)", next < types ? services(next..<next + 2) : end)
			}
		}
		let library = Loop.values + [type("Room", isSeam: true, ["@Forwarded public let pass: Pass", Loop.Place.lazy.declaration]), doorOf("Room")]
		return [module("Feature", library), module("App", app, importing: ["Feature"])]
	}

	/// `Service0`, which builds `Service1`, and so on, the last of which has the declarations `end`.
	private static func chain(ofTypes types: Int, endingIn end: [String]) -> [String] {
		(0..<types).map { index in
			type("Service\(index)", index + 1 < types ? ["@Instantiated public let service\(index + 1): Service\(index + 1)"] : end)
		}
	}

	private static let renamedPass = "@Received(fulfilledByDependencyNamed: \"pass\", ofType: Pass.self, erasedToConcreteExistential: true) public let pass: AnyPass"

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps of `readingFillTrees` that generating `modules` takes, and whether SafeDI refuses them.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsReadingFillTrees(_ modules: [ModuleFixture]) async throws -> (steps: Int, isRefused: Bool) {
		let work = GenerationWorkTotals()
		let isRefused: Bool
		do {
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			isRefused = false
		} catch is SafeDIToolMultiModuleTestError {
			isRefused = true
		}
		return (work.recorded.filter { $0.step == .readingFillTrees }.reduce(0) { $0 + $1.elementCount }, isRefused)
	}

	/// Expects `modules` to generate and compile, and their build to construct the values that `probes` describe as the same
	/// modules do with no type of the library a seam.
	private static func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], probes: [DifferentialValueProbe], filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
