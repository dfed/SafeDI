import Foundation
let traceIsOn = ProcessInfo.processInfo.environment["SAFEDI_WHY"] != nil
func trace(_ text: @autoclosure () -> String) { if traceIsOn { FileHandle.standardError.write(Data(("WHY " + text() + "\n").utf8)) } }
func traced(_ refusal: NodeRecordRefusal, file: StaticString = #fileID, line: Int = #line) -> NodeRecordRefusal { trace("\(refusal) \(file):\(line)"); return refusal }
func tracedFailure<T>(_ refusal: TypeKeyRefusal, file: StaticString = #fileID, line: Int = #line) -> Result<T, TypeKeyRefusal> { trace("\(refusal) \(file):\(line)"); return .failure(refusal) }
func tracedFalse(file: StaticString = #fileID, line: Int = #line) -> Bool { trace("false \(file):\(line)"); return false }
