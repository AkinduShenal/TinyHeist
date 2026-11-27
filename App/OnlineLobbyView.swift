import SwiftUI

@MainActor
struct OnlineLobbyView: View {
    @ObservedObject var session: OnlineSession
    @ObservedObject var preferences: Preferences
    let campaign: Campaign
    @State private var code = ""
    @State private var connectionSettings = false
    var body: some View {
        ZStack {
            HeistTheme.background.ignoresSafeArea()
            if session.snapshot != nil, let content = session.content, ["playing", "finished"].contains(session.room?.phase ?? "") {
                OnlineGameplayView(session: session, preferences: preferences, content: content)
            } else {
                VStack(spacing: 12) {
                    HStack {
                        Text("Play together").font(.system(size: 28, weight: .bold, design: .rounded))
                        Spacer()
                        Button { connectionSettings = true } label: { Image(systemName: "antenna.radiowaves.left.and.right").frame(width: 48, height: 48) }
                            .buttonStyle(.plain).accessibilityLabel("Connection settings").accessibilityIdentifier("onlineConnection")
                        Button("Home") { session.leave() }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("onlineHome")
                    }
                    ScrollView {
                        if let room = session.room { roomPanel(room) }
                        else { entry }
                        if let error = session.error {
                            Text(error).font(.system(size: 13)).foregroundStyle(HeistTheme.gold).padding(.top, 10).accessibilityIdentifier("onlineError")
                        }
                    }.scrollIndicators(.hidden)
                }.padding(24)
            }
        }
        .sheet(isPresented: $connectionSettings) { OnlineConnectionView(session: session) }
    }
    private var entry: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                OperativePortrait(operative: preferences.selectedOperative).frame(width: 60, height: 60)
                TextField("Your name", text: $session.name).textFieldStyle(.roundedBorder).foregroundStyle(.black)
                    .autocorrectionDisabled().accessibilityIdentifier("onlineName")
                Text("2–4 players").font(.system(size: 14, weight: .semibold)).foregroundStyle(HeistTheme.teal)
            }
            HStack(alignment: .top, spacing: 16) {
                Panel {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Bring your crew").font(.system(size: 21, weight: .bold, design: .rounded))
                        Text("Create a private room and share its code.").font(.system(size: 14)).foregroundStyle(HeistTheme.muted)
                        Button("Create room") { session.create(operative: preferences.selectedOperative) }
                            .buttonStyle(HeistButtonStyle(primary: true)).disabled(!session.configured || session.connection == "connecting").accessibilityIdentifier("createRoom")
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                Panel {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Have a code?").font(.system(size: 21, weight: .bold, design: .rounded))
                        TextField("ROOM CODE", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled().textFieldStyle(.roundedBorder).foregroundStyle(.black).accessibilityIdentifier("roomCodeInput")
                        Button("Join room") { session.join(code: code.trimmingCharacters(in: .whitespacesAndNewlines), operative: preferences.selectedOperative) }
                            .buttonStyle(HeistButtonStyle(primary: true)).disabled(!session.configured || code.trimmingCharacters(in: .whitespacesAndNewlines).count != 6 || session.connection == "connecting").accessibilityIdentifier("joinRoom")
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !session.configured {
                Button("Connect the room server") { connectionSettings = true }.buttonStyle(HeistButtonStyle()).accessibilityIdentifier("configureServer")
            }
            if session.connection == "connecting" { ProgressView("Connecting to the room server…").tint(HeistTheme.teal) }
        }
    }
    private func roomPanel(_ room: OnlineRoom) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("ROOM CODE").font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundStyle(HeistTheme.muted)
                    Text(room.code).font(.system(size: 34, weight: .black, design: .monospaced)).foregroundStyle(HeistTheme.gold).accessibilityIdentifier("onlineRoomCode")
                }
                ShareLink(item: "Join my Tiny Heist room: \(room.code)") { Label("Share", systemImage: "square.and.arrow.up") }.buttonStyle(HeistButtonStyle())
                Spacer()
                Picker("Map", selection: Binding(get: { room.mapID }, set: { session.chooseMap($0) })) {
                    ForEach(campaign.levels) { level in Text(level.content.map.name).tag(level.id) }
                }.pickerStyle(.menu).tint(HeistTheme.teal).disabled(!session.isHost || room.phase != "lobby").accessibilityIdentifier("onlineMap")
            }
            ForEach(room.members) { member in
                HStack(spacing: 12) {
                    OperativePortrait(operative: member.operative).frame(width: 36, height: 36)
                    Text(member.name).font(.system(size: 16, weight: .semibold))
                    if member.id == room.hostID { Image(systemName: "crown.fill").foregroundStyle(HeistTheme.gold).accessibilityLabel("Host") }
                    if member.id == session.playerID { Text("YOU").font(.system(size: 10, weight: .bold)).foregroundStyle(HeistTheme.teal) }
                    Spacer()
                    Label(!member.connected ? "Reconnecting" : member.ready ? "Ready" : "Not ready", systemImage: !member.connected ? "wifi.exclamationmark" : member.ready ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(member.ready ? HeistTheme.teal : HeistTheme.muted)
                }.padding(10).background(HeistTheme.panel, in: RoundedRectangle(cornerRadius: 12))
            }
            if room.phase == "lobby" {
                if session.isHost {
                    Button("Start mission") { session.start() }.buttonStyle(HeistButtonStyle(primary: true))
                        .disabled(room.members.count < 2 || room.members.contains { !$0.ready || !$0.connected }).accessibilityIdentifier("onlineStart")
                    Text("Everyone must be ready. Shared loot; one escape wins for the crew.").font(.system(size: 12)).foregroundStyle(HeistTheme.muted)
                } else {
                    let ready = room.members.first { $0.id == session.playerID }?.ready == true
                    Button(ready ? "Not ready" : "I'm ready") { session.ready(!ready) }.buttonStyle(HeistButtonStyle(primary: !ready)).accessibilityIdentifier("onlineReady")
                }
            } else { Text("Starting \(room.countdown.map { $0 > 0 ? "in \($0)…" : "…" } ?? "…")").font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(HeistTheme.gold) }
        }
    }
}

@MainActor
struct OnlineConnectionView: View {
    @ObservedObject var session: OnlineSession
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Room server") {
                    TextField("wss://your-server/rooms", text: $session.serverAddress).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL).accessibilityIdentifier("onlineServerAddress")
                    Text("Use the same server address as your crew. Public connections use secure WSS.").font(.callout)
                }
                if !session.configured { Text("The room service has not been connected yet. Free-hosting setup is included with this project.").foregroundStyle(.secondary) }
            }
            .navigationTitle("Connection")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { session.saveAddress(); dismiss() }.disabled(!session.configured).accessibilityIdentifier("saveOnlineServer") }
            }
        }
    }
}
