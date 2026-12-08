import AppKit
import SwiftUI

/// 一張卡片：頂部是來源 app 的色帶，中間是內容，底部是時間與大小。
struct CardView: View {
    let content: CardContent
    let isSelected: Bool
    var now: Date = .now

    var body: some View {
        VStack(spacing: 0) {
            header
            contentBody
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            footer
        }
        .frame(width: ShelfMetrics.cardWidth, height: ShelfMetrics.cardHeight)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(.rect(cornerRadius: ShelfMetrics.cardCornerRadius))
        // 陰影只畫在卡片底板上；直接加在整張卡片上，裡面每個字都會多一層陰影。
        .background {
            RoundedRectangle(cornerRadius: ShelfMetrics.cardCornerRadius)
                .fill(Color(nsColor: .textBackgroundColor))
                .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
        }
        .overlay {
            if isSelected {
                // controlAccentColor 跟著系統強調色；Color.accentColor 在面板沒變成 key 時會變灰。
                RoundedRectangle(cornerRadius: ShelfMetrics.cardCornerRadius + 4)
                    .strokeBorder(Color(nsColor: .controlAccentColor), lineWidth: 3)
                    .padding(-4)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(CardFormatting.label(content.kind))
                    .font(.system(size: 15, weight: .semibold))
                Text(content.appName)
                    .font(.system(size: 11))
                    .opacity(0.85)
            }
            .foregroundStyle(.white)
            .lineLimit(1)
            Spacer(minLength: 0)
            if let icon = content.appIcon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 38, height: 38)
                    .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(height: ShelfMetrics.headerHeight)
        .background(content.tint)
    }

    @ViewBuilder
    private var contentBody: some View {
        switch content.body {
        case .text(let text):
            Text(text)
                .font(.system(size: 13))
                .lineSpacing(2)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(12)
        case .rich(let text):
            Text(text)
                .lineSpacing(2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(12)
        case .link(let host, let url):
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "link")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(content.tint)
                    .frame(width: 30, height: 30)
                    .background(content.tint.opacity(0.14), in: .circle)
                Text(host)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
                Text(url)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12)
        case .image(let image?):
            // 圖片放在 overlay 裡填滿再裁切，才不會把整張卡片撐大、蓋掉色帶和底部。
            Color.clear.overlay {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            }
            .clipped()
        case .image(nil):
            Image(systemName: "photo")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.tertiary)
        case .files(let files):
            FilesBody(files: files)
        }
    }

    private var footer: some View {
        HStack {
            Text(CardFormatting.relativeTime(content.date, now: now))
            Spacer()
            if let detail = content.detail { Text(detail) }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: ShelfMetrics.footerHeight)
    }
}

/// 檔案：一個時顯示大圖示與檔名；多個時把前三個圖示疊起來。
private struct FilesBody: View {
    let files: [CardContent.FileEntry]

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                ForEach(Array(files.prefix(3).enumerated().reversed()), id: \.offset) { index, file in
                    Image(nsImage: file.icon)
                        .resizable()
                        .frame(width: 68, height: 68)
                        .rotationEffect(.degrees(files.count == 1 ? 0 : Double(index - 1) * -8))
                        .offset(x: files.count == 1 ? 0 : CGFloat(index - 1) * 16)
                        .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                }
            }
            .frame(height: 80)
            Text(files.count == 1 ? files[0].name : localized("\(files[0].name) and \(files.count - 1) more"))
                .font(.system(size: 12, weight: .medium))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
