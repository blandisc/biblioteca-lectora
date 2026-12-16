import Foundation
import LectoraCore
func measure(_ run: () throws -> Void) rethrows -> Double {
    let start = DispatchTime.now().uptimeNanoseconds
    try run()
    return Double(DispatchTime.now().uptimeNanoseconds - start)/1e6
}
func benchmark(_ n:Int) throws {
    let fm=FileManager.default
    let dir=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at:dir,withIntermediateDirectories:false)
    defer { try? fm.removeItem(at:dir) }
    let notes=NoteFolder(url:dir)
    let body=String(repeating:"a",count:2048)
    let log=ChangeLog(directory:dir.appendingPathComponent("log"),deviceID:"local")
    let clock=HybridLogicalClock(node:"local")
    var count=0
    for i in 1...n {
        try Data("# N\(i)\n\(body)".utf8).write(to:notes.file(for:"N\(i)"))
        let changes=Book(title:"Libro \(i)",authors:["Autor \(i % 10)"],tags:["Ensayo"]).changes(clock:clock)
        count += changes.count
        try log.append(changes)
    }
    for j in 1...3 {
        let save=try measure { _=try notes.save(text:"# N1\n\(body)\(j)",fileName:"N1") }
        let reload=measure { precondition(notes.all().count==n) }
        var changes=[Change]()
        let read=try measure { changes=try log.readAll().changes }
        precondition(changes.count==count)
        let build=measure { var s=LibraryState(); s.apply(changes); precondition(s.books().count==n) }
        print(n,count,j,[save,reload,read,build].map {String(format:"%.2f",$0)}); fflush(stdout)
    }
}
for n in [100,1000,10000] {try autoreleasepool {try benchmark(n)}}
