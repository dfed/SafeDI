import Foundation

func zzTraceNil<T>(_ file: StaticString, _ line: Int) -> T? {
	if ProcessInfo.processInfo.environment["ZZ_TRACE_NIL"] != nil {
		FileHandle.standardError.write(Data("ZZ nil \(file):\(line)\n".utf8))
	}
	return nil
}

func zzTraceFail<T>(_ file: StaticString, _ line: Int) -> T? {
	if ProcessInfo.processInfo.environment["ZZ_TRACE_NIL"] != nil {
		FileHandle.standardError.write(Data("ZZ fail \(file):\(line)\n".utf8))
	}
	return nil
}

func zzTraceFalse(_ file: StaticString, _ line: Int) -> Bool {
	if ProcessInfo.processInfo.environment["ZZ_TRACE_NIL"] != nil {
		FileHandle.standardError.write(Data("ZZ false \(file):\(line)\n".utf8))
	}
	return false
}

func zzLog(_ message: @autoclosure () -> String) {
	if ProcessInfo.processInfo.environment["ZZ_TRACE_NIL"] != nil {
		FileHandle.standardError.write(Data("ZZ \(message())\n".utf8))
	}
}

func zzTwoWays(_ line: Int = #line) -> NodeRecordRefusal {
	zzLog("twoWays refusal at NodeRecords.swift:\(line)")
	return .cycleMemberBuiltTwoWays
}
