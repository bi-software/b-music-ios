import SwiftUI

struct PlaylistCard: View {
    let name: String
    let cover: String
    var plays: Int64 = 0
    var caption: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            CoverImage(url: cover, size: 300, corner: 10)
                .aspectRatio(1, contentMode: .fit)
                .overlay(alignment: .topTrailing) {
                    if plays > 0 {
                        Label(Format.count(plays), lucide: .play)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.35), in: Capsule())
                            .padding(6)
                    }
                }
            Text(name)
                .font(.footnote)
                .foregroundStyle(.primary)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            if !caption.isEmpty {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

struct ArtistRow: View {
    let artist: ArtistSummary

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: artist.avatar, size: 120, corner: 23, placeholder: .user)
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(artist.name).lineLimit(1)
                if !artist.alias.isEmpty {
                    Text(artist.alias)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

struct AlbumRow: View {
    let album: AlbumSummary

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: album.cover, size: 120, corner: 6)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(album.name).lineLimit(1)
                Text([album.artists, Format.date(milliseconds: album.published)].filter { !$0.isEmpty }
                        .joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

struct PlaylistRow: View {
    let name: String
    let cover: String
    var caption: String = ""

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: cover, size: 120, corner: 6)
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(name).lineLimit(1)
                if !caption.isEmpty {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

enum Grid {
    static let cards = [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 14, alignment: .top)]
}

struct SectionTitle: View {
    let title: String
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.title3.weight(.bold))
            Spacer()
            if let action {
                Button("查看全部", action: action)
                    .font(.subheadline)
            }
        }
    }
}
