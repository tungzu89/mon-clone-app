# MonClone — app clone Muse đa tài khoản cho iPhone

App iOS tự dựng của Tùng Zu: 1 app chứa nhiều **ngăn**, mỗi ngăn là 1 tài khoản Muse riêng.

## Mỗi ngăn tách nhau bằng gì

- Mỗi ngăn dùng `WKWebsiteDataStore(forIdentifier:)` (API chính thức của Apple, iOS 17+) — một kho cookie / local storage / cache **bền và riêng hoàn toàn** cho ngăn đó. Đăng nhập ngăn này không dính ngăn kia, không dính Safari, không dính app Muse chính.
- Bên trong mỗi ngăn vẫn là bản web `muse.ai` (không phải app Muse native — không ai clone được app native).
- WebView của ngăn được giữ sống khi chuyển ngăn: chuyển qua lại không tải lại, không mất phiên.

## Proxy riêng từng ngăn

- Vào mục quản lý ngăn (nút hình người + bánh răng) → sửa ngăn → mục "Đường đi".
- Để trống: ngăn đi thẳng bằng IP nhà.
- Điền proxy HTTP CONNECT hoặc SOCKS5 (host, port, tài khoản/mật khẩu nếu có): **chỉ ngăn đó** đi qua proxy (`WKWebsiteDataStore.proxyConfigurations`), các ngăn khác không bị ảnh hưởng. Sửa proxy xong cần mở lại app.
- Mở sẵn 3 ngăn mẫu: **MonZ, MonX, MonY**. Gợi ý vận hành: MonZ + MonX để trống (IP nhà), MonY điền proxy đầu ra nước ngoài.
- Lưu ý: proxy ở đây là **máy chủ proxy** (host:port), không phải app VPN toàn máy. VPN dạng app trên iPhone không gán riêng cho từng ngăn được; muốn MonY đi đường riêng trong app này thì cần thông tin proxy (nhiều nhà VPN có cung cấp đầu SOCKS5/HTTP riêng).
- Nút "…" dưới thanh công cụ có mục **Kiểm tra IP ngăn này** để đối chiếu IP từng ngăn trước khi dùng thật.

## Build ra file IPA

Máy của MonZ là Linux (không có Xcode) nên IPA được build bằng **GitHub Actions** (máy macOS của GitHub):

1. Tùng tạo repo GitHub public trống (MonZ không tự tạo repo được — GitHub App bị chặn quyền tạo), ví dụ tên `mon-clone-app`, không tick README/.gitignore/license.
2. MonZ đẩy toàn bộ source này lên repo.
3. Actions tự chạy workflow **Build unsigned IPA** → tải file `MonClone-unsigned.ipa` ở mục Artifacts của lần chạy.

IPA này **chưa ký** — đó là cố ý: ký bằng danh tính của ai thì cài bằng đường của người đó.

## Cài lên iPhone (khâu ký)

Chọn 1 đường sau khi có IPA:

- **SideStore / AltStore**: tự ký bằng Apple ID của chính Tùng, phải gia hạn định kỳ (7 ngày với Apple ID thường).
- **TrollStore**: chỉ chạy trên một số bản iOS nhất định, cài 1 lần không cần gia hạn.
- Không dùng dịch vụ ký thuê / chứng chỉ lạ: dễ bị Apple thu hồi giữa chừng và bên ký nắm được thông tin máy.

## Giới hạn đã biết

- Cần iOS 17 trở lên (API kho dữ liệu theo hồ sơ + proxy theo kho chỉ có từ iOS 17).
- Đăng nhập Google trong WebView đôi khi bị Google chặn ở cửa sổ phụ; app đã xử lý cửa sổ phụ bằng cách tải trong cùng ngăn, nếu vẫn bị chặn thì đăng nhập bằng email/mật khẩu trong ngăn.
- Tải file trong WebView còn ở mức cơ bản ở bản 1.0.
- Mật khẩu proxy lưu trong file cấu hình của app (trong hộp cát riêng của app trên máy); không gửi đi đâu ngoài máy chủ proxy của chính ngăn đó.
