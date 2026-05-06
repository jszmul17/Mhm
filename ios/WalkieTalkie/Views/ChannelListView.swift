import SwiftUI

struct ChannelListView: View {
    @EnvironmentObject var session: AppSession
    @State private var showCreate = false
    @State private var showJoin = false

    var body: some View {
        List {
            if session.channels.isEmpty {
                Section {
                    Text("No channels yet. Create one for your crew, or join with a 6-character code.")
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(session.channels) { channel in
                Button {
                    Task { await session.setActive(channel) }
                } label: {
                    HStack {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading) {
                            Text(channel.name).font(.headline)
                            Text("Code: \(channel.code)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .navigationTitle("Walkie")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Create channel", systemImage: "plus") { showCreate = true }
                    Button("Join with code", systemImage: "qrcode") { showJoin = true }
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showCreate) { CreateChannelSheet() }
        .sheet(isPresented: $showJoin) { JoinChannelSheet() }
        .refreshable {
            try? await session.refreshChannels()
        }
    }
}

struct CreateChannelSheet: View {
    @EnvironmentObject var session: AppSession
    @Environment(\.dismiss) var dismiss
    @State private var name: String = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Roofing Crew", text: $name)
                        .textInputAutocapitalization(.words)
                }
            }
            .navigationTitle("New channel")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Create") {
                        Task {
                            busy = true
                            defer { busy = false }
                            do {
                                _ = try await session.createChannel(name: name)
                                dismiss()
                            } catch {
                                session.lastError = error.localizedDescription
                            }
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || busy)
                }
            }
        }
    }
}

struct JoinChannelSheet: View {
    @EnvironmentObject var session: AppSession
    @Environment(\.dismiss) var dismiss
    @State private var code: String = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section("6-character invite code") {
                    TextField("ABC123", text: $code)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(.title2, design: .monospaced))
                }
            }
            .navigationTitle("Join channel")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Join") {
                        Task {
                            busy = true
                            defer { busy = false }
                            do {
                                _ = try await session.joinChannel(code: code.uppercased())
                                dismiss()
                            } catch {
                                session.lastError = error.localizedDescription
                            }
                        }
                    }
                    .disabled(code.count != 6 || busy)
                }
            }
        }
    }
}
