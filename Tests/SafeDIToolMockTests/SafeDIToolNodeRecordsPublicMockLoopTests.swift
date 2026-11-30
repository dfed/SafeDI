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

/// A loop of builders in a public mock's own tree (`generateMock: .public`), whose members another module's mock may pass:
/// the public mock takes each member its root receives as an optional parameter and builds the loop where none is passed.
/// The cells compare values with the walk's around the loop, each builder called until it is called twice on a path (three
/// builds of a member: two laps), for a loop at the public mock's root and at a level below it, with no member, one member
/// and every member passed, each override set alone and all together. Node records do not lay out a public mock's own world yet;
/// once they do, each cell compares the laid-out mock's values with these.
struct SafeDIToolNodeRecordsPublicMockLoopTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Values

	/// Where the loop is in the public mock's tree.
	enum LoopPlace: String, CaseIterable, CustomTestStringConvertible {
		/// `Screen`, the public mock's root, declares the loop's members.
		case root
		/// `Holder`, which `Screen` instantiates, declares them.
		case level

		var testDescription: String {
			rawValue
		}
	}

	/// Which of the loop's members `App`'s mock passes the public mock.
	enum PassedMembers: String, CaseIterable, CustomTestStringConvertible {
		case none
		case some
		case every

		var testDescription: String {
			rawValue
		}
	}

	@Test(.mockEndState, arguments: LoopPlace.allCases, PassedMembers.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenPublicMocksLoopIsOverriddenOnEveryLap(place: LoopPlace, passed: PassedMembers) async throws {
		let modules = Self.modules(place: place, passed: passed)
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		filesToDelete += filesMade
		let overrides = Self.overrides(place: place, passed: passed)
		var probes = [DifferentialValueProbe("Root.mock()")]
		for override in overrides {
			probes.append(DifferentialValueProbe(name: "only \(override.marker)", expression: Self.mockCall(overriding: [override])))
		}
		probes.append(DifferentialValueProbe(name: "every override", expression: Self.mockCall(overriding: overrides)))
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		let pinnedValues: [String: String] = [
			// The values run to 841 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"root none": "sha256 af566fd232e045cce6620dbea40d4d0d02b751df4c3d0dbecfe0f913d3d5d77a, 841 lines",
			// The values run to 1233 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"root some": "sha256 705d2e81fdd1e8d231d0edbbed3d4947834f039d491241731cc19ad5fd8bf05e, 1233 lines",
			// The values run to 1191 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"root every": "sha256 86f66c0700775a3f40e4eeb38fe7560b5ab9d31084a5494ce3b094ef2dce680c, 1191 lines",
			// The values run to 851 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"level none": "sha256 e03449c9663406b7bd838245cc813d1858397060a19bd23df581635718a417b8, 851 lines",
			// The values run to 1425 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"level some": "sha256 13699103d961e33937645946f434e7d6c9261de732559620f37f4088b1c804b9, 1425 lines",
			// The values run to 1205 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"level every": "sha256 50e4c37179983c58fb22737f0388be2c442302ef78e458c77723edffae5beb70, 1205 lines",
		]
		let values = try #require(pinnedValues["\(place.rawValue) \(passed.rawValue)"])
		MockEndState.expectValues(description, values)
		// Every override the walk reads marks the value its closure built.
		for marker in Self.markersRead(place: place, passed: passed) {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	/// An override a probe sets: where it sits in `Root.mock`'s overrides, its label there, and the value it is set to, which
	/// marks what it builds with `marker`.
	struct Override {
		enum Level {
			case root
			case screen
			case holder
		}

		let level: Level
		let label: String
		let marker: String

		var value: String {
			switch label {
			case "aBuilder":
				".init(leaf: { marked(Leaf(), \"\(marker).leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"\(marker)\") })"
			case "bBuilder":
				"{ marked(B(aBuilder: $0), \"\(marker)\") }"
			default:
				"{ marked(Leaf(), \"\(marker)\") }"
			}
		}
	}

	/// Every override of the case, in the order each initializer takes its labels.
	private static func overrides(place: LoopPlace, passed: PassedMembers) -> [Override] {
		let root: [Override] = passed == .none ? [] : [
			Override(level: .root, label: "aBuilder", marker: "root.aBuilder"),
			Override(level: .root, label: "bBuilder", marker: "root.bBuilder"),
		]
		func at(_ level: Override.Level, _ labels: [String]) -> [Override] {
			labels.map { Override(level: level, label: $0, marker: "\(level).\($0)") }
		}
		switch (place, passed) {
		case (.root, .none):
			return root + at(.screen, ["aBuilder", "bBuilder", "leaf"])
		case (.root, .some):
			return root + at(.screen, ["bBuilder", "aBuilder", "leaf"])
		case (.root, .every):
			return root + at(.screen, ["leaf", "aBuilder", "bBuilder"])
		case (.level, .none):
			return root + at(.holder, ["aBuilder", "bBuilder", "leaf"])
		case (.level, .some):
			return root + at(.screen, ["aBuilder", "bBuilder"]) + at(.holder, ["bBuilder", "leaf"])
		case (.level, .every):
			return root + at(.screen, ["aBuilder", "bBuilder"]) + at(.holder, ["leaf"])
		}
	}

	/// The markers of the overrides the walk reads. The public mock reads a member's override only where it builds the
	/// member, which it does not where the member is passed; at a level, the public mock's own overrides of the members
	/// build only the fallback of a member that is passed, so a level with a member passed reads none of them.
	private static func markersRead(place: LoopPlace, passed: PassedMembers) -> [String] {
		let root = ["root.aBuilder", "root.aBuilder.leaf", "root.bBuilder"]
		switch (place, passed) {
		case (.root, .none):
			return ["screen.aBuilder", "screen.aBuilder.leaf", "screen.bBuilder", "screen.leaf"]
		case (.root, .some):
			return root + ["screen.bBuilder", "screen.leaf"]
		case (.root, .every):
			return root + ["screen.leaf"]
		case (.level, .none):
			return ["holder.aBuilder", "holder.aBuilder.leaf", "holder.bBuilder", "holder.leaf"]
		case (.level, .some):
			return root + ["holder.bBuilder", "holder.leaf"]
		case (.level, .every):
			return root + ["holder.leaf"]
		}
	}

	/// `Root.mock` with `overrides` set.
	private static func mockCall(overriding overrides: [Override]) -> String {
		func arguments(_ level: Override.Level) -> [String] {
			overrides.filter { $0.level == level }.map { "\($0.label): \($0.value)" }
		}
		let holder = arguments(.holder)
		let screen = arguments(.screen) + (holder.isEmpty ? [] : ["holder: .init(\(holder.joined(separator: ", ")))"])
		let root = arguments(.root) + (screen.isEmpty ? [] : ["screen: .init(\(screen.joined(separator: ", ")))"])
		return "Root.mock(safeDIOverrides: .init(\(root.joined(separator: ", "))))"
	}

	@Test(.mockEndState, arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenLoopOfBuildersInsidePublicMocksFillIsOverriddenOnEveryLap(consumerFillsPlace: Bool) async throws {
		let modules = Self.fillModules(consumerFillsPlace: consumerFillsPlace)
		var filesMade = [URL]()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		filesToDelete += filesMade
		let passed = "Root.mock(gadgetBuilder: { marked(Stub(), \"passed\") })"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: consumerFillsPlace ? [DifferentialValueProbe("Root.mock()"), DifferentialValueProbe(name: "passed gadget", expression: passed)] : [DifferentialValueProbe(name: "passed gadget", expression: passed)],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		let pinnedValues: [String: String] = [
			"true": """
			probe Root.mock()
			<1> Root
			  outer: <2> Outer
			    inner: <3> Inner
			      service: <4> Default
			        gadget: <5> Live
			          marker: String "built"
			        loopABuilder: <6> Instantiator<LoopA>
			          instantiate(): <7> LoopA
			            gadget: <8> Live
			              marker: String "built"
			            loopBBuilder: <9> Instantiator<LoopB>
			              instantiate(): <10> LoopB
			                gadget: <11> Live
			                  marker: String "built"
			                loopABuilder: <12> Instantiator<LoopA>
			                  instantiate(): <13> LoopA
			                    gadget: <14> Live
			                      marker: String "built"
			                    loopBBuilder: <15> Instantiator<LoopB>
			                      instantiate(): <16> LoopB
			                        gadget: <17> Live
			                          marker: String "built"
			                        loopABuilder: <18> Instantiator<LoopA>
			                          instantiate(): <19> LoopA
			                            gadget: <20> Live
			                              marker: String "built"
			                            loopBBuilder: <21> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                          instantiate() again: <22> LoopA
			                            gadget: <23> Live
			                              marker: String "built"
			                            loopBBuilder: <24> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                      instantiate() again: <25> LoopB
			                        gadget: <26> Live
			                          marker: String "built"
			                        loopABuilder: <27> Instantiator<LoopA>
			                          instantiate(): <28> LoopA
			                            gadget: <29> Live
			                              marker: String "built"
			                            loopBBuilder: <30> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                  instantiate() again: <31> LoopA
			                    gadget: <32> Live
			                      marker: String "built"
			                    loopBBuilder: <33> Instantiator<LoopB>
			                      instantiate(): <34> LoopB
			                        gadget: <35> Live
			                          marker: String "built"
			                        loopABuilder: <36> Instantiator<LoopA>
			                          instantiate(): <37> LoopA
			                            gadget: <38> Live
			                              marker: String "built"
			                            loopBBuilder: <39> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			              instantiate() again: <40> LoopB
			                gadget: <41> Live
			                  marker: String "built"
			                loopABuilder: <42> Instantiator<LoopA>
			                  instantiate(): <43> LoopA
			                    gadget: <44> Live
			                      marker: String "built"
			                    loopBBuilder: <45> Instantiator<LoopB>
			                      instantiate(): <46> LoopB
			                        gadget: <47> Live
			                          marker: String "built"
			                        loopABuilder: <48> Instantiator<LoopA>
			                          instantiate(): <49> LoopA
			                            gadget: <50> Live
			                              marker: String "built"
			                            loopBBuilder: <51> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			          instantiate() again: <52> LoopA
			            gadget: <53> Live
			              marker: String "built"
			            loopBBuilder: <54> Instantiator<LoopB>
			              instantiate(): <55> LoopB
			                gadget: <56> Live
			                  marker: String "built"
			                loopABuilder: <57> Instantiator<LoopA>
			                  instantiate(): <58> LoopA
			                    gadget: <59> Live
			                      marker: String "built"
			                    loopBBuilder: <60> Instantiator<LoopB>
			                      instantiate(): <61> LoopB
			                        gadget: <62> Live
			                          marker: String "built"
			                        loopABuilder: <63> Instantiator<LoopA>
			                          instantiate(): <64> LoopA
			                            gadget: <65> Live
			                              marker: String "built"
			                            loopBBuilder: <66> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			        loopBBuilder: <67> Instantiator<LoopB>
			          instantiate(): <68> LoopB
			            gadget: <69> Live
			              marker: String "built"
			            loopABuilder: <70> Instantiator<LoopA>
			              instantiate(): <71> LoopA
			                gadget: <72> Live
			                  marker: String "built"
			                loopBBuilder: <73> Instantiator<LoopB>
			                  instantiate(): <74> LoopB
			                    gadget: <75> Live
			                      marker: String "built"
			                    loopABuilder: <76> Instantiator<LoopA>
			                      instantiate(): <77> LoopA
			                        gadget: <78> Live
			                          marker: String "built"
			                        loopBBuilder: <79> Instantiator<LoopB>
			                          instantiate(): <80> LoopB
			                            gadget: <81> Live
			                              marker: String "built"
			                            loopABuilder: <82> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                          instantiate() again: <83> LoopB
			                            gadget: <84> Live
			                              marker: String "built"
			                            loopABuilder: <85> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                      instantiate() again: <86> LoopA
			                        gadget: <87> Live
			                          marker: String "built"
			                        loopBBuilder: <88> Instantiator<LoopB>
			                          instantiate(): <89> LoopB
			                            gadget: <90> Live
			                              marker: String "built"
			                            loopABuilder: <91> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                  instantiate() again: <92> LoopB
			                    gadget: <93> Live
			                      marker: String "built"
			                    loopABuilder: <94> Instantiator<LoopA>
			                      instantiate(): <95> LoopA
			                        gadget: <96> Live
			                          marker: String "built"
			                        loopBBuilder: <97> Instantiator<LoopB>
			                          instantiate(): <98> LoopB
			                            gadget: <99> Live
			                              marker: String "built"
			                            loopABuilder: <100> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			              instantiate() again: <101> LoopA
			                gadget: <102> Live
			                  marker: String "built"
			                loopBBuilder: <103> Instantiator<LoopB>
			                  instantiate(): <104> LoopB
			                    gadget: <105> Live
			                      marker: String "built"
			                    loopABuilder: <106> Instantiator<LoopA>
			                      instantiate(): <107> LoopA
			                        gadget: <108> Live
			                          marker: String "built"
			                        loopBBuilder: <109> Instantiator<LoopB>
			                          instantiate(): <110> LoopB
			                            gadget: <111> Live
			                              marker: String "built"
			                            loopABuilder: <112> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			          instantiate() again: <113> LoopB
			            gadget: <114> Live
			              marker: String "built"
			            loopABuilder: <115> Instantiator<LoopA>
			              instantiate(): <116> LoopA
			                gadget: <117> Live
			                  marker: String "built"
			                loopBBuilder: <118> Instantiator<LoopB>
			                  instantiate(): <119> LoopB
			                    gadget: <120> Live
			                      marker: String "built"
			                    loopABuilder: <121> Instantiator<LoopA>
			                      instantiate(): <122> LoopA
			                        gadget: <123> Live
			                          marker: String "built"
			                        loopBBuilder: <124> Instantiator<LoopB>
			                          instantiate(): <125> LoopB
			                            gadget: <126> Live
			                              marker: String "built"
			                            loopABuilder: <127> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			        marker: String "built"
			      marker: String "built"
			    marker: String "built"
			probe passed gadget
			<1> Root
			  outer: <2> Outer
			    inner: <3> Inner
			      service: <4> Default
			        gadget: <5> Stub
			          marker: String "passed"
			        loopABuilder: <6> Instantiator<LoopA>
			          instantiate(): <7> LoopA
			            gadget: <8> Stub
			              marker: String "passed"
			            loopBBuilder: <9> Instantiator<LoopB>
			              instantiate(): <10> LoopB
			                gadget: <11> Stub
			                  marker: String "passed"
			                loopABuilder: <12> Instantiator<LoopA>
			                  instantiate(): <13> LoopA
			                    gadget: <14> Stub
			                      marker: String "passed"
			                    loopBBuilder: <15> Instantiator<LoopB>
			                      instantiate(): <16> LoopB
			                        gadget: <17> Stub
			                          marker: String "passed"
			                        loopABuilder: <18> Instantiator<LoopA>
			                          instantiate(): <19> LoopA
			                            gadget: <20> Stub
			                              marker: String "passed"
			                            loopBBuilder: <21> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                          instantiate() again: <22> LoopA
			                            gadget: <23> Stub
			                              marker: String "passed"
			                            loopBBuilder: <24> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                      instantiate() again: <25> LoopB
			                        gadget: <26> Stub
			                          marker: String "passed"
			                        loopABuilder: <27> Instantiator<LoopA>
			                          instantiate(): <28> LoopA
			                            gadget: <29> Stub
			                              marker: String "passed"
			                            loopBBuilder: <30> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                  instantiate() again: <31> LoopA
			                    gadget: <32> Stub
			                      marker: String "passed"
			                    loopBBuilder: <33> Instantiator<LoopB>
			                      instantiate(): <34> LoopB
			                        gadget: <35> Stub
			                          marker: String "passed"
			                        loopABuilder: <36> Instantiator<LoopA>
			                          instantiate(): <37> LoopA
			                            gadget: <38> Stub
			                              marker: String "passed"
			                            loopBBuilder: <39> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			              instantiate() again: <40> LoopB
			                gadget: <41> Stub
			                  marker: String "passed"
			                loopABuilder: <42> Instantiator<LoopA>
			                  instantiate(): <43> LoopA
			                    gadget: <44> Stub
			                      marker: String "passed"
			                    loopBBuilder: <45> Instantiator<LoopB>
			                      instantiate(): <46> LoopB
			                        gadget: <47> Stub
			                          marker: String "passed"
			                        loopABuilder: <48> Instantiator<LoopA>
			                          instantiate(): <49> LoopA
			                            gadget: <50> Stub
			                              marker: String "passed"
			                            loopBBuilder: <51> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			          instantiate() again: <52> LoopA
			            gadget: <53> Stub
			              marker: String "passed"
			            loopBBuilder: <54> Instantiator<LoopB>
			              instantiate(): <55> LoopB
			                gadget: <56> Stub
			                  marker: String "passed"
			                loopABuilder: <57> Instantiator<LoopA>
			                  instantiate(): <58> LoopA
			                    gadget: <59> Stub
			                      marker: String "passed"
			                    loopBBuilder: <60> Instantiator<LoopB>
			                      instantiate(): <61> LoopB
			                        gadget: <62> Stub
			                          marker: String "passed"
			                        loopABuilder: <63> Instantiator<LoopA>
			                          instantiate(): <64> LoopA
			                            gadget: <65> Stub
			                              marker: String "passed"
			                            loopBBuilder: <66> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			        loopBBuilder: <67> Instantiator<LoopB>
			          instantiate(): <68> LoopB
			            gadget: <69> Stub
			              marker: String "passed"
			            loopABuilder: <70> Instantiator<LoopA>
			              instantiate(): <71> LoopA
			                gadget: <72> Stub
			                  marker: String "passed"
			                loopBBuilder: <73> Instantiator<LoopB>
			                  instantiate(): <74> LoopB
			                    gadget: <75> Stub
			                      marker: String "passed"
			                    loopABuilder: <76> Instantiator<LoopA>
			                      instantiate(): <77> LoopA
			                        gadget: <78> Stub
			                          marker: String "passed"
			                        loopBBuilder: <79> Instantiator<LoopB>
			                          instantiate(): <80> LoopB
			                            gadget: <81> Stub
			                              marker: String "passed"
			                            loopABuilder: <82> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                          instantiate() again: <83> LoopB
			                            gadget: <84> Stub
			                              marker: String "passed"
			                            loopABuilder: <85> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                      instantiate() again: <86> LoopA
			                        gadget: <87> Stub
			                          marker: String "passed"
			                        loopBBuilder: <88> Instantiator<LoopB>
			                          instantiate(): <89> LoopB
			                            gadget: <90> Stub
			                              marker: String "passed"
			                            loopABuilder: <91> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                  instantiate() again: <92> LoopB
			                    gadget: <93> Stub
			                      marker: String "passed"
			                    loopABuilder: <94> Instantiator<LoopA>
			                      instantiate(): <95> LoopA
			                        gadget: <96> Stub
			                          marker: String "passed"
			                        loopBBuilder: <97> Instantiator<LoopB>
			                          instantiate(): <98> LoopB
			                            gadget: <99> Stub
			                              marker: String "passed"
			                            loopABuilder: <100> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			              instantiate() again: <101> LoopA
			                gadget: <102> Stub
			                  marker: String "passed"
			                loopBBuilder: <103> Instantiator<LoopB>
			                  instantiate(): <104> LoopB
			                    gadget: <105> Stub
			                      marker: String "passed"
			                    loopABuilder: <106> Instantiator<LoopA>
			                      instantiate(): <107> LoopA
			                        gadget: <108> Stub
			                          marker: String "passed"
			                        loopBBuilder: <109> Instantiator<LoopB>
			                          instantiate(): <110> LoopB
			                            gadget: <111> Stub
			                              marker: String "passed"
			                            loopABuilder: <112> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			          instantiate() again: <113> LoopB
			            gadget: <114> Stub
			              marker: String "passed"
			            loopABuilder: <115> Instantiator<LoopA>
			              instantiate(): <116> LoopA
			                gadget: <117> Stub
			                  marker: String "passed"
			                loopBBuilder: <118> Instantiator<LoopB>
			                  instantiate(): <119> LoopB
			                    gadget: <120> Stub
			                      marker: String "passed"
			                    loopABuilder: <121> Instantiator<LoopA>
			                      instantiate(): <122> LoopA
			                        gadget: <123> Stub
			                          marker: String "passed"
			                        loopBBuilder: <124> Instantiator<LoopB>
			                          instantiate(): <125> LoopB
			                            gadget: <126> Stub
			                              marker: String "passed"
			                            loopABuilder: <127> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			        marker: String "built"
			      marker: String "built"
			    marker: String "built"

			""",
			"false": """
			probe passed gadget
			<1> Root
			  outer: <2> Outer
			    inner: <3> Inner
			      service: <4> Default
			        gadget: <5> Stub
			          marker: String "passed"
			        loopABuilder: <6> Instantiator<LoopA>
			          instantiate(): <7> LoopA
			            gadget: <8> Stub
			              marker: String "passed"
			            loopBBuilder: <9> Instantiator<LoopB>
			              instantiate(): <10> LoopB
			                gadget: <11> Stub
			                  marker: String "passed"
			                loopABuilder: <12> Instantiator<LoopA>
			                  instantiate(): <13> LoopA
			                    gadget: <14> Stub
			                      marker: String "passed"
			                    loopBBuilder: <15> Instantiator<LoopB>
			                      instantiate(): <16> LoopB
			                        gadget: <17> Stub
			                          marker: String "passed"
			                        loopABuilder: <18> Instantiator<LoopA>
			                          instantiate(): <19> LoopA
			                            gadget: <20> Stub
			                              marker: String "passed"
			                            loopBBuilder: <21> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                          instantiate() again: <22> LoopA
			                            gadget: <23> Stub
			                              marker: String "passed"
			                            loopBBuilder: <24> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                      instantiate() again: <25> LoopB
			                        gadget: <26> Stub
			                          marker: String "passed"
			                        loopABuilder: <27> Instantiator<LoopA>
			                          instantiate(): <28> LoopA
			                            gadget: <29> Stub
			                              marker: String "passed"
			                            loopBBuilder: <30> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                  instantiate() again: <31> LoopA
			                    gadget: <32> Stub
			                      marker: String "passed"
			                    loopBBuilder: <33> Instantiator<LoopB>
			                      instantiate(): <34> LoopB
			                        gadget: <35> Stub
			                          marker: String "passed"
			                        loopABuilder: <36> Instantiator<LoopA>
			                          instantiate(): <37> LoopA
			                            gadget: <38> Stub
			                              marker: String "passed"
			                            loopBBuilder: <39> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			              instantiate() again: <40> LoopB
			                gadget: <41> Stub
			                  marker: String "passed"
			                loopABuilder: <42> Instantiator<LoopA>
			                  instantiate(): <43> LoopA
			                    gadget: <44> Stub
			                      marker: String "passed"
			                    loopBBuilder: <45> Instantiator<LoopB>
			                      instantiate(): <46> LoopB
			                        gadget: <47> Stub
			                          marker: String "passed"
			                        loopABuilder: <48> Instantiator<LoopA>
			                          instantiate(): <49> LoopA
			                            gadget: <50> Stub
			                              marker: String "passed"
			                            loopBBuilder: <51> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			          instantiate() again: <52> LoopA
			            gadget: <53> Stub
			              marker: String "passed"
			            loopBBuilder: <54> Instantiator<LoopB>
			              instantiate(): <55> LoopB
			                gadget: <56> Stub
			                  marker: String "passed"
			                loopABuilder: <57> Instantiator<LoopA>
			                  instantiate(): <58> LoopA
			                    gadget: <59> Stub
			                      marker: String "passed"
			                    loopBBuilder: <60> Instantiator<LoopB>
			                      instantiate(): <61> LoopB
			                        gadget: <62> Stub
			                          marker: String "passed"
			                        loopABuilder: <63> Instantiator<LoopA>
			                          instantiate(): <64> LoopA
			                            gadget: <65> Stub
			                              marker: String "passed"
			                            loopBBuilder: <66> Instantiator<LoopB> (not called: LoopA.loopBBuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			        loopBBuilder: <67> Instantiator<LoopB>
			          instantiate(): <68> LoopB
			            gadget: <69> Stub
			              marker: String "passed"
			            loopABuilder: <70> Instantiator<LoopA>
			              instantiate(): <71> LoopA
			                gadget: <72> Stub
			                  marker: String "passed"
			                loopBBuilder: <73> Instantiator<LoopB>
			                  instantiate(): <74> LoopB
			                    gadget: <75> Stub
			                      marker: String "passed"
			                    loopABuilder: <76> Instantiator<LoopA>
			                      instantiate(): <77> LoopA
			                        gadget: <78> Stub
			                          marker: String "passed"
			                        loopBBuilder: <79> Instantiator<LoopB>
			                          instantiate(): <80> LoopB
			                            gadget: <81> Stub
			                              marker: String "passed"
			                            loopABuilder: <82> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                          instantiate() again: <83> LoopB
			                            gadget: <84> Stub
			                              marker: String "passed"
			                            loopABuilder: <85> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                      instantiate() again: <86> LoopA
			                        gadget: <87> Stub
			                          marker: String "passed"
			                        loopBBuilder: <88> Instantiator<LoopB>
			                          instantiate(): <89> LoopB
			                            gadget: <90> Stub
			                              marker: String "passed"
			                            loopABuilder: <91> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                  instantiate() again: <92> LoopB
			                    gadget: <93> Stub
			                      marker: String "passed"
			                    loopABuilder: <94> Instantiator<LoopA>
			                      instantiate(): <95> LoopA
			                        gadget: <96> Stub
			                          marker: String "passed"
			                        loopBBuilder: <97> Instantiator<LoopB>
			                          instantiate(): <98> LoopB
			                            gadget: <99> Stub
			                              marker: String "passed"
			                            loopABuilder: <100> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			              instantiate() again: <101> LoopA
			                gadget: <102> Stub
			                  marker: String "passed"
			                loopBBuilder: <103> Instantiator<LoopB>
			                  instantiate(): <104> LoopB
			                    gadget: <105> Stub
			                      marker: String "passed"
			                    loopABuilder: <106> Instantiator<LoopA>
			                      instantiate(): <107> LoopA
			                        gadget: <108> Stub
			                          marker: String "passed"
			                        loopBBuilder: <109> Instantiator<LoopB>
			                          instantiate(): <110> LoopB
			                            gadget: <111> Stub
			                              marker: String "passed"
			                            loopABuilder: <112> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			          instantiate() again: <113> LoopB
			            gadget: <114> Stub
			              marker: String "passed"
			            loopABuilder: <115> Instantiator<LoopA>
			              instantiate(): <116> LoopA
			                gadget: <117> Stub
			                  marker: String "passed"
			                loopBBuilder: <118> Instantiator<LoopB>
			                  instantiate(): <119> LoopB
			                    gadget: <120> Stub
			                      marker: String "passed"
			                    loopABuilder: <121> Instantiator<LoopA>
			                      instantiate(): <122> LoopA
			                        gadget: <123> Stub
			                          marker: String "passed"
			                        loopBBuilder: <124> Instantiator<LoopB>
			                          instantiate(): <125> LoopB
			                            gadget: <126> Stub
			                              marker: String "passed"
			                            loopABuilder: <127> Instantiator<LoopA> (not called: LoopB.loopABuilder is being called twice on this path)
			                            marker: String "built"
			                        marker: String "built"
			                    marker: String "built"
			                marker: String "built"
			            marker: String "built"
			        marker: String "built"
			      marker: String "built"
			    marker: String "built"

			""",
		]
		let values = try #require(pinnedValues[String(consumerFillsPlace)])
		MockEndState.expectValues(description, values)
		// The passed builder builds every gadget around the loop.
		#expect(description.contains("\"passed\""), "No value is marked passed:\n\(description)")
		#expect(description.contains("LoopB"), "The loop is not walked:\n\(description)")
	}

	// MARK: Fixtures

	/// `Feed` declares the loop `A` → `bBuilder` → `B` → `aBuilder` → `A` and `Screen`'s public mock; `App`'s `Root`
	/// instantiates `screen`, and the loop's members it passes.
	private static func modules(place: LoopPlace, passed: PassedMembers) -> [ModuleFixture] {
		let members = [("aBuilder", "A"), ("bBuilder", "B")]
		let passedLabels: Set<String> = switch passed {
		case .none: []
		case .some: ["aBuilder"]
		case .every: ["aBuilder", "bBuilder"]
		}
		let loopDeclarations = members.map { label, type in
			"    @\(passedLabels.contains(label) ? "Received" : "Instantiated") let \(label): Instantiator<\(type)>"
		}
		let loopParameters = members.map { label, type in "\(label): Instantiator<\(type)>" }.joined(separator: ", ")
		let loopAssignments = members.map { label, _ in "        self.\(label) = \(label)" }
		let owner = switch place {
		case .root:
			"""
			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, Marked {
			    init(\(loopParameters), leaf: Leaf) {
			\(loopAssignments.joined(separator: "\n"))
			        self.leaf = leaf
			    }

			\(loopDeclarations.joined(separator: "\n"))
			    @Instantiated let leaf: Leaf
			    public var marker = "built"
			}
			"""
		case .level:
			"""
			@Instantiable(generateMock: .public)
			public final class Screen: Instantiable, Marked {
			    init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			    public var marker = "built"
			}

			@Instantiable
			public final class Holder: Instantiable, Marked {
			    init(\(loopParameters), leaf: Leaf) {
			\(loopAssignments.joined(separator: "\n"))
			        self.leaf = leaf
			    }

			\(loopDeclarations.joined(separator: "\n"))
			    @Instantiated let leaf: Leaf
			    public var marker = "built"
			}
			"""
		}
		let feed = """
		import SafeDI

		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}

		@Instantiable
		public final class A: Instantiable, Marked {
		    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
		        self.bBuilder = bBuilder
		        self.leaf = leaf
		    }

		    @Received let bBuilder: Instantiator<B>
		    @Instantiated let leaf: Leaf
		    public var marker = "built"
		}

		@Instantiable
		public final class B: Instantiable, Marked {
		    public init(aBuilder: Instantiator<A>) {
		        self.aBuilder = aBuilder
		    }

		    @Received let aBuilder: Instantiator<A>
		    public var marker = "built"
		}

		@Instantiable
		public final class Leaf: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}

		\(owner)
		"""
		let rootMembers = passed == .none ? [] : members
		let rootParameters = (rootMembers.map { label, type in "\(label): Instantiator<\(type)>" } + ["screen: Screen"]).joined(separator: ", ")
		let rootAssignments = (rootMembers.map(\.0) + ["screen"]).map { "        self.\($0) = \($0)" }.joined(separator: "\n")
		let rootDeclarations = (rootMembers.map { label, type in "    @Instantiated let \(label): Instantiator<\(type)>" } + ["    @Instantiated let screen: Screen"]).joined(separator: "\n")
		let app = """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(\(rootParameters)) {
		\(rootAssignments)
		    }

		\(rootDeclarations)
		}
		"""
		return [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": app], dependencies: ["Feed"]),
		]
	}

	/// `Session` declares `Inner`, a `.public` type whose initializer is `internal`, holding a place of `Service`; `Feed`
	/// declares `Outer`, a `.public` type that builds `Inner`, and fills the place with `Default`, which holds a place of
	/// `Gadget` that only `App` fills and the builders of `LoopA` and `LoopB`, which receive each other's and each hold a
	/// place of `Gadget`: a loop of builders inside the fill. `App`'s `Root` builds `Outer`, and `Live` fills `Gadget`, or
	/// nothing does and `Root`'s mock takes its builder. `Stub`, a plain class, is the gadget a probe passes.
	private static func fillModules(consumerFillsPlace: Bool) -> [ModuleFixture] {
		let marked = """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		"""
		let session = """
		import SafeDI

		\(marked)

		public protocol Service: AnyObject {}

		@Instantiable(generateMock: .public)
		public final class Inner: Instantiable, Marked {
		    init(service: any Service) {
		        self.service = service
		    }

		    @Instantiated let service: any Service
		    public var marker = "built"
		}
		"""
		let feed = """
		import SafeDI
		import Session

		public protocol Gadget: AnyObject {}

		public final class Stub: Gadget, Marked {
		    public init() {}

		    public var marker = "built"
		}

		@Instantiable(generateMock: .public)
		public final class Outer: Instantiable, Marked {
		    init(inner: Inner) {
		        self.inner = inner
		    }

		    @Instantiated let inner: Inner
		    public var marker = "built"
		}

		@Instantiable
		public final class LoopA: Instantiable, Marked {
		    public init(gadget: any Gadget, loopBBuilder: Instantiator<LoopB>) {
		        self.gadget = gadget
		        self.loopBBuilder = loopBBuilder
		    }

		    @Instantiated let gadget: any Gadget
		    @Received let loopBBuilder: Instantiator<LoopB>
		    public var marker = "built"
		}

		@Instantiable
		public final class LoopB: Instantiable, Marked {
		    public init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>) {
		        self.gadget = gadget
		        self.loopABuilder = loopABuilder
		    }

		    @Instantiated let gadget: any Gadget
		    @Received let loopABuilder: Instantiator<LoopA>
		    public var marker = "built"
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class Default: Service, Instantiable, Marked {
		    public init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>, loopBBuilder: Instantiator<LoopB>) {
		        self.gadget = gadget
		        self.loopABuilder = loopABuilder
		        self.loopBBuilder = loopBBuilder
		    }

		    @Instantiated let gadget: any Gadget
		    @Instantiated let loopABuilder: Instantiator<LoopA>
		    @Instantiated let loopBBuilder: Instantiator<LoopB>
		    public var marker = "built"
		}
		"""
		let live = consumerFillsPlace ? """

		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class Live: Gadget, Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""" : ""
		let app = """
		import Feed
		import SafeDI
		import Session

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(outer: Outer) {
		        self.outer = outer
		    }

		    @Instantiated let outer: Outer
		}
		""" + live
		return [
			ModuleFixture(name: "Session", packageName: "sessionpkg", swiftFileContentByFilePath: ["Inner.swift": session]),
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Outer.swift": feed], dependencies: ["Session"]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": app], dependencies: ["Feed", "Session"]),
		]
	}

	private var filesToDelete: [URL]
}
