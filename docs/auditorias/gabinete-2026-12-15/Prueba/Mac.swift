import Foundation
import LectoraCore
let isReturn = CommandLine.arguments.count > 1
let folder = NoteFolder(url: URL(fileURLWithPath: isReturn ? "Retorno" : "Envio"))
let log = ChangeLog(directory: folder.url.appendingPathComponent("registro"), deviceID:"mac")
if !isReturn {
 try folder.save(text:"Sol          azul mar. Fin.",fileName:"Viaje")
 try log.append([Change(hlc:HLC(wallMillis:1,counter:0,node:"mac"),entity:.progress,entityID:UUID(),field:"cfi",value:.string("pdf:17"))])
} else {
 let changes=try log.readAll().changes
 var state=LibraryState()
 state.apply(changes)
 let actual = folder.all().first(where: { $0.fileName == "Viaje" })?.text ?? ""
 print(actual,changes.count)
 guard changes.count==2,actual.hasSuffix("iPhone · Sol azul mar."),state.fields(of:.progress,id:changes[0].entityID)?["cfi"] == .string("comic:36:2") else { exit(1) }
 print("Mac → iPhone → Mac verificado")
}
