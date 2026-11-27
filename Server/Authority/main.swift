import Foundation
import GameCore

struct Command: Decodable {
    var op: String
    var room: String
    var mapID: String?
    var members: [OnlineMember]?
    var inputs: [String: PlayerInput]?
    var playerID: String?
}
struct Reply: Encodable {
    var room: String
    var snapshot: CooperativeSnapshot?
    var error: String?
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys]
let dataDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "GameData")
var rooms: [String: CooperativeGame] = [:]
do {
    _ = try Campaign.load(directory: dataDirectory)
    print("{\"room\":\"\",\"ready\":true}"); fflush(stdout)
} catch {
    FileHandle.standardError.write(Data("Game content could not be loaded.\n".utf8)); exit(1)
}
func send(_ reply: Reply) {
    guard let data = try? encoder.encode(reply), let text = String(data: data, encoding: .utf8) else { return }
    print(text)
    fflush(stdout)
}
while let line = readLine() {
    do {
        guard line.utf8.count <= 65_536 else { continue }
        let command = try JSONDecoder().decode(Command.self, from: Data(line.utf8))
        switch command.op {
        case "start":
            guard rooms.count < 20 || rooms[command.room] != nil, let mapID = command.mapID, let members = command.members else { throw ContentError.invalid("Invalid room setup.") }
            let content = try GameContent.load(directory: dataDirectory, missionID: mapID)
            rooms[command.room] = try CooperativeGame(content: content, members: members)
            send(Reply(room: command.room, snapshot: rooms[command.room]?.snapshot()))
        case "tick":
            guard var room = rooms[command.room] else { continue }
            room.tick(inputs: command.inputs ?? [:])
            if room.world.tick % 2 == 0 || room.world.outcome != .playing { send(Reply(room: command.room, snapshot: room.snapshot())) }
            rooms[command.room] = room
        case "snapshot":
            send(Reply(room: command.room, snapshot: rooms[command.room]?.snapshot()))
        case "remove":
            if let id = command.playerID { rooms[command.room]?.removePlayer(id) }
        case "close": rooms[command.room] = nil
        default: throw ContentError.invalid("Unknown authority command.")
        }
    } catch {
        let room = (try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])?["room"] as? String ?? ""
        send(Reply(room: room, error: error.localizedDescription))
    }
}
