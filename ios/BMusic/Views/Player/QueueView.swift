import SwiftUI

struct QueueView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var queue = Live<[Song]>(BMKit.queue)
    @State private var confirmingClear = false

    var body: some View {
        NavigationStack {
            let songs = queue.value ?? []
            let current = app.player.value?.index ?? -1
            ScrollViewReader { reader in
                List {
                    Group {
                        ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                            Button {
                                BMKit.jump(index)
                            } label: {
                                HStack(spacing: 12) {
                                    if index == current {
                                        NowPlayingBars()
                                            .foregroundStyle(Color.brand)
                                            .frame(width: 22)
                                    } else {
                                        Text("\(index + 1)")
                                            .font(.footnote.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(width: 22)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(song.name)
                                            .foregroundStyle(index == current ? Color.brand : .primary)
                                            .lineLimit(1)
                                        Text(song.artists)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(index)
                            .swipeActions {
                                Button("移除", role: .destructive) {
                                    BMKit.removeFromQueue(index)
                                }
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .pageBackground()
                .overlay {
                    if songs.isEmpty {
                        ContentUnavailableView {
                            Label("播放列表是空的", lucide: .listMusic)
                        }
                    }
                }
                .onAppear {
                    if current >= 0 {
                        reader.scrollTo(current, anchor: .center)
                    }
                }
            }
            .navigationTitle("播放列表 (\(songs.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button("清空", role: .destructive) {
                        confirmingClear = true
                    }
                    .disabled(songs.isEmpty)
                }
            }
            .confirmationDialog("清空播放列表？", isPresented: $confirmingClear, titleVisibility: .visible) {
                Button("清空", role: .destructive) {
                    BMKit.clearQueue()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .task {
            await queue.follow(every: .milliseconds(300))
        }
        .accessibilityIdentifier("queue")
    }
}
