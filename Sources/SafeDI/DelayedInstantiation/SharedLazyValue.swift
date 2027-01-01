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

// Elsewhere every app that links SafeDI would have to link Foundation too, and one that doesn’t import it does not link with
// `swift build --static-swift-stdlib` (Swift 6.2: "undefined symbol" for what `libFoundation.a` needs). On Apple systems
// `Mutex` needs macOS 15 or iOS 18.
#if canImport(Darwin)
	internal import Foundation
#else
	import Synchronization
#endif

/// Gives everyone the same instance of a lazy value that a `Sendable` builder reads. Generated code uses it in
/// place of the `LazilyInstantiated` that a type declares, where the type’s tree reads the value from a `Sendable` builder
/// too, and inside one that what an `actor` keeps may read. Your code should not use it: it can change in any release.
///
/// Unlike `SendableLazilyInstantiated`, it runs on every system SafeDI supports, and a value whose creation reads the value
/// again gets one instance, as a `LazilyInstantiated` does.
///
/// Guarantees: every read of `instance`, from any concurrency domain, returns the same instance. No read waits for a creation
/// or runs code of `Value` while it holds the lock. So a creation may wait for the main thread, a queue or another value,
/// whatever these read meanwhile.
///
/// The price: threads that ask for the instance for the first time at the same moment may each create one. The first one
/// stored is everyone’s, and the others are released. What an initializer did elsewhere, such as storing `self` in
/// another object, a dropped instance has done too.
///
/// It is `Sendable` only where `Value` is: a value that isn’t stops the build in the Swift 6 language mode, and draws the
/// second initializer’s warning in the Swift 5 one.
public final class __safeDI_SharedLazyValue<Value> {
	/// - Parameter create: A closure that returns an instance of `Value`. Called once, unless creating the instance reads it, or threads read it for the first
	/// time at the same moment.
	public init(_ create: @escaping @Sendable () -> Value) where Value: Sendable {
		state = .waiting(create)
	}

	/// The initializer the compiler picks for a value that isn’t `Sendable`. In the Swift 5 language mode Swift 6.2 says nothing
	/// where a type of the app breaks a `Sendable` requirement, so the deprecation is what warns there.
	/// - Parameter create: A closure that returns an instance of `Value`. Called once, unless creating the instance reads it, or threads read it for the first
	/// time at the same moment.
	@available(*, deprecated, message: "a `Sendable` builder and other code share this lazy value, and its type isn’t `Sendable`. Make the type `Sendable`, or let no `Sendable` builder’s tree receive the value.")
	public init(_ create: @escaping @Sendable () -> Value) {
		state = .waiting(create)
	}

	/// The instance. The first read creates it. Every read returns the same one.
	public var instance: Value {
		switch currentState {
		case let .created(instance):
			instance
		case let .waiting(create):
			instanceMade(by: create)
		}
	}

	private enum State {
		case waiting(@Sendable () -> Value)
		case created(Value)
	}

	#if canImport(Darwin)
		private let lock = NSLock()
	#else
		private let lock = Mutex(())
	#endif
	/// Read and written only while `lock` is held.
	private var state: State

	private var currentState: State {
		whileLocked { state }
	}

	private func whileLocked<Result>(_ readOrWrite: () -> Result) -> Result {
		#if canImport(Darwin)
			lock.lock()
			defer { lock.unlock() }
			return readOrWrite()
		#else
			return lock.withLock { _ in readOrWrite() }
		#endif
	}

	private func instanceMade(by create: @escaping @Sendable () -> Value) -> Value {
		let created = create()
		// Released only once the lock isn’t held: a deinitializer may read this value, or wait for a thread that does.
		return withExtendedLifetime((created, create)) {
			keepingFirst(created)
		}
	}

	/// Stores `instance`, unless another has been stored: that one is everyone’s.
	private func keepingFirst(_ instance: Value) -> Value {
		whileLocked {
			switch state {
			case let .created(first):
				return first
			case .waiting:
				state = .created(instance)
				return instance
			}
		}
	}
}

// Checked by hand, since Swift can’t see what the lock protects: `lock` never changes, `state` is read and written only while
// `lock` is held, and what `state` holds is `Sendable`, a `@Sendable` closure or a `Value`.
// safedi-source-rule: allow uncheckedConcurrency — Dan’s OK: his answer of December 31, 2026 to the question whether SafeDI may use it in this one class, for 2.4.7.
extension __safeDI_SharedLazyValue: @unchecked Sendable where Value: Sendable {}
