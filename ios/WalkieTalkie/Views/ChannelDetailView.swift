import SwiftUI

struct ChannelDetailView: View {
    @EnvironmentObject var session: AppSession
    let channel: Channel

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text(channel.name).font(.largeTitle.bold())
                Text("Invite code: \(channel.code)")
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 32)

            Spacer()

            if let speaker = session.currentSpeaker, !session.isTransmitting {
                Label("\(speaker) is talking", systemImage: "waveform")
                    .font(.title3)
                    .foregroundStyle(.orange)
            }

            TalkButton(isOn: session.isTransmitting) {
                Task { await session.toggleTransmit() }
            }

            Text(session.isTransmitting ? "Tap to stop" : "Tap to talk")
                .foregroundStyle(.secondary)

            Spacer()

            Button(role: .destructive) {
                Task { await session.leaveActive() }
            } label: {
                Label("Leave channel", systemImage: "xmark.circle")
            }
            .padding(.bottom)
        }
        .navigationBarBackButtonHidden(true)
    }
}

private struct TalkButton: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isOn ? Color.red : Color.orange)
                    .frame(width: 200, height: 200)
                    .shadow(color: (isOn ? Color.red : Color.orange).opacity(0.45), radius: 20)
                Image(systemName: isOn ? "waveform" : "mic.fill")
                    .font(.system(size: 70, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isOn ? 1.05 : 1.0)
        .animation(.spring(duration: 0.25), value: isOn)
        .sensoryFeedback(.impact, trigger: isOn)
    }
}
