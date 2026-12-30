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

internal import Foundation

/// Creates a lazy value that a `Sendable` builder reads, once, whichever thread reads it first. Generated code uses it in
/// place of the `LazilyInstantiated` that a type declares, where the type’s tree reads the value from a `Sendable` builder
/// too. Your code should not use it: it can change in any release.
///
/// Unlike `SendableLazilyInstantiated`, it runs on every system SafeDI supports, and a value whose creation reads the value
/// again gets one instance, as a `LazilyInstantiated` does.
///
/// Guarantees: every read of `instance`, from any concurrency domain, returns the same instance. A read waits for no thread
/// but one that creates this instance, and for that one only where it isn’t itself waiting for the reading thread. So two
/// values that make each other on two threads each get an instance, and neither thread waits forever.
///
/// It can’t know what a creation waits for elsewhere: an initializer that calls `DispatchQueue.main.sync` never returns
/// while the main thread waits for its instance.
///
/// It is `Sendable` only where `Value` is: a value that isn’t stops the build in the Swift 6 language mode, and draws the
/// second initializer’s warning in the Swift 5 one.
public final class __safeDI_SharedLazyValue<Value> {
	/// - Parameter create: A closure that returns an instance of `Value`. Called once, unless creating the instance reads it.
	public init(_ create: @escaping @Sendable () -> Value) where Value: Sendable {
		state = .waiting(create)
	}

	/// The initializer the compiler picks for a value that isn’t `Sendable`. In the Swift 5 language mode Swift 6.2 says nothing
	/// where a type of the app breaks a `Sendable` requirement, so the deprecation is what warns there.
	/// - Parameter create: A closure that returns an instance of `Value`. Called once, unless creating the instance reads it.
	@available(*, deprecated, message: "a `Sendable` builder and other code share this lazy value, and its type isn’t `Sendable`. Make the type `Sendable`, or let no `Sendable` builder’s tree receive the value.")
	public init(_ create: @escaping @Sendable () -> Value) {
		state = .waiting(create)
	}

	/// The instance. The first read creates it. Every later read returns the same one.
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

	private let lock = NSLock()
	/// Read and written only while `lock` is held.
	private var state: State

	private var currentState: State {
		lock.lock()
		defer { lock.unlock() }
		return state
	}

	private func instanceMade(by create: @Sendable () -> Value) -> Value {
		let key = ObjectIdentifier(self)
		let mayCreate = SharedCreations.all.begin(key) {
			if case .created = currentState {
				true
			} else {
				false
			}
		}
		if mayCreate {
			defer { SharedCreations.all.end(key) }
			return keepingFirst(create())
		} else {
			// The thread that created the instance has stored it.
			return instance
		}
	}

	/// Stores `instance`, unless its creation, or a thread that couldn’t wait for it, has stored one: that one is everyone’s.
	private func keepingFirst(_ instance: Value) -> Value {
		lock.lock()
		defer { lock.unlock() }
		switch state {
		case let .created(first):
			return first
		case .waiting:
			state = .created(instance)
			return instance
		}
	}
}

extension __safeDI_SharedLazyValue: @unchecked Sendable where Value: Sendable {}

/// Which threads create which values, and which wait for one: what tells a wait that would never end. A read of a value that
/// has been created asks nothing of it.
private final class SharedCreations: @unchecked Sendable {
	static let all = SharedCreations()

	/// Held only while the two dictionaries are read or written, never while a value is created.
	private let condition = NSCondition()
	/// The threads that create a value, by the value.
	private var threadsCreating = [ObjectIdentifier: [ObjectIdentifier]]()
	/// The value a thread waits for, by the thread.
	private var valueAwaited = [ObjectIdentifier: ObjectIdentifier]()

	/// Returns once `value` has been created, or the calling thread may create it, and says whether it may.
	func begin(_ value: ObjectIdentifier, unless hasInstance: () -> Bool) -> Bool {
		let thread = ObjectIdentifier(Thread.current)
		condition.lock()
		defer { condition.unlock() }
		while !hasInstance() {
			guard isCreated(value, byThreadThatDoesNotAwait: thread) else {
				threadsCreating[value, default: []].append(thread)
				return true
			}
			valueAwaited[thread] = value
			condition.wait()
			valueAwaited[thread] = nil
		}
		return false
	}

	/// Notes that the calling thread no longer creates `value`, and wakes the threads that wait.
	func end(_ value: ObjectIdentifier) {
		let thread = ObjectIdentifier(Thread.current)
		condition.lock()
		defer { condition.unlock() }
		if let index = threadsCreating[value]?.lastIndex(of: thread) {
			threadsCreating[value]?.remove(at: index)
		}
		if threadsCreating[value]?.isEmpty == true {
			threadsCreating[value] = nil
		}
		condition.broadcast()
	}

	/// Whether some thread creates `value`, and none that does is `thread` or waits, by way of others, for `thread`.
	private func isCreated(_ value: ObjectIdentifier, byThreadThatDoesNotAwait thread: ObjectIdentifier) -> Bool {
		guard threadsCreating[value] != nil else { return false }
		var visited = Set([value])
		var toVisit = [value]
		while let next = toVisit.popLast() {
			for creator in threadsCreating[next] ?? [] {
				if creator == thread {
					return false
				} else if let awaited = valueAwaited[creator], visited.insert(awaited).inserted {
					toVisit.append(awaited)
				}
			}
		}
		return true
	}
}
