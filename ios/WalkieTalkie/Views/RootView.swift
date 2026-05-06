import SwiftUI

struct RootView: View {
    @EnvironmentObject var session: AppSession

    var body: some View {
        NavigationStack {
            if let active = session.activeChannel {
                ChannelDetailView(channel: active)
            } else {
                ChannelListView()
            }
        }
        .alert("Error", isPresented: Binding(
            get: { session.lastError != nil },
            set: { if !$0 { session.lastError = nil } }
        )) {
            Button("OK") { session.lastError = nil }
        } message: {
            Text(session.lastError ?? "")
        }
    }
}
