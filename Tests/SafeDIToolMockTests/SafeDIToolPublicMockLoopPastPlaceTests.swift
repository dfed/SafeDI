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

/// A public mock whose fill builds the called library again, in a loop that goes on past the filled place: `App`’s `Harbor`
/// fills `any Beacon`, a place of the `Shelf` that `Drawing`’s `Queue` builds, and builds `Loader`, whose loop builds `Queue`
/// again. `Queue` forwards a `Token`, which the place, held by `Shelf`, doesn’t take.
struct SafeDIToolPublicMockLoopPastPlaceTests: ~Copyable {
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
	mutating func mock_holdsReleasedValues_whenItsFillBuildsQueueThatForwardsWhatThePlaceDoesNotTake() async throws {
		try await expectReleasedValues(
			of: Self.modules,
			showing: """
			func shelf(openedBy desk: Desk) -> Shelf {
				desk.loaderBuilder.instantiate().secondBuilder.instantiate().queueBuilder.instantiate(Token()).shelfBuilder.instantiate()
			}
			final class Buoy: Beacon {}
			final class Radar: Detecting {}
			for (title, harbor) in [("nothing passed", Harbor.mock()), ("radar passed", Harbor.mock(detectingOptionalBuilder: { Radar() })), ("buoy passed", Harbor.mock(beaconSendableBuilder: { Buoy() }))] {
				let desk = harbor.deskBuilder.instantiate()
				walk.show("\\(title), detecting", desk.detecting as Any)
				let beacon = shelf(openedBy: desk).harbor
				print("\\(title), the shelf’s beacon is a \\(type(of: beacon))")
				guard let innerHarbor = beacon as? Harbor else { continue }
				let innerDesk = innerHarbor.deskBuilder.instantiate()
				walk.show("\\(title), detecting in the second round", innerDesk.detecting as Any)
				print("\\(title), the second shelf’s beacon is a \\(type(of: shelf(openedBy: innerDesk).harbor))")
			}
			""",
			printed: """
			nothing passed, detecting = nil
			nothing passed, the shelf’s beacon is a Harbor
			nothing passed, detecting in the second round = nil
			nothing passed, the second shelf’s beacon is a Harbor
			radar passed, detecting = Radar#1
			radar passed, the shelf’s beacon is a Harbor
			radar passed, detecting in the second round = nil
			radar passed, the second shelf’s beacon is a Harbor
			buoy passed, detecting = nil
			buoy passed, the shelf’s beacon is a Buoy
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let modules = [
		ModuleFixture(name: "Drawing", packageName: "Shop", swiftFileContent: ["""
		import SafeDI

		public protocol Beacon: Sendable {}

		public protocol Detecting: Sendable {}

		public final class Token: Sendable {
		    public init() {}
		}

		@Instantiable(generateDependencyTree: true)
		public final class Loader: Instantiable, Sendable {
		    public init(firstBuilder: SendableInstantiator<Editor>, secondBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>) {
		        self.firstBuilder = firstBuilder
		        self.secondBuilder = secondBuilder
		        self.queueBuilder = queueBuilder
		    }

		    @Instantiated public let firstBuilder: SendableInstantiator<Editor>
		    @Instantiated public let secondBuilder: SendableInstantiator<Editor>
		    @Instantiated public let queueBuilder: SendableInstantiator<Queue>
		}

		@Instantiable
		public final class Editor: Instantiable {
		    public init(firstBuilder: SendableInstantiator<Editor>, queueBuilder: SendableInstantiator<Queue>, againBuilder: SendableInstantiator<Loader>) {
		        self.firstBuilder = firstBuilder
		        self.queueBuilder = queueBuilder
		        self.againBuilder = againBuilder
		    }

		    @Received public let firstBuilder: SendableInstantiator<Editor>
		    @Received public let queueBuilder: SendableInstantiator<Queue>
		    @Instantiated public let againBuilder: SendableInstantiator<Loader>
		}

		@Instantiable(generateMock: .public)
		public final class Queue: Instantiable {
		    init(token: Token, shelfBuilder: SendableInstantiator<Shelf>) {
		        self.token = token
		        self.shelfBuilder = shelfBuilder
		    }

		    @Forwarded public let token: Token
		    @Instantiated public let shelfBuilder: SendableInstantiator<Shelf>
		}

		@Instantiable
		public final class Shelf: Instantiable {
		    public init(harbor: any Beacon) {
		        self.harbor = harbor
		    }

		    @Instantiated public let harbor: any Beacon
		}
		"""]),
		ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
		import Drawing
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [Beacon.self], generateMock: .public)
		public final class Harbor: Instantiable, Beacon, @unchecked Sendable {
		    public init(deskBuilder: Instantiator<Desk>) {
		        self.deskBuilder = deskBuilder
		    }

		    @Instantiated public let deskBuilder: Instantiator<Desk>
		}

		@Instantiable
		public final class Desk: Instantiable {
		    public init(loaderBuilder: SendableInstantiator<Loader>, detecting: (any Detecting)?) {
		        self.loaderBuilder = loaderBuilder
		        self.detecting = detecting
		    }

		    @Instantiated public let loaderBuilder: SendableInstantiator<Loader>
		    @Instantiated(onlyIfAvailable: true) public let detecting: (any Detecting)?
		}
		"""], dependencies: ["Drawing"]),
	]
}
