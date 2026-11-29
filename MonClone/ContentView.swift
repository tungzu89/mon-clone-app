import SwiftUI
import WebKit

struct WebViewContainer: UIViewRepresentable {
    let holder: ProfileWebView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        attach(to: container)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        if holder.webView.superview !== container {
            attach(to: container)
        }
    }

    private func attach(to container: UIView) {
        let wv = holder.webView
        wv.removeFromSuperview()
        wv.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(wv)
        NSLayoutConstraint.activate([
            wv.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            wv.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            wv.topAnchor.constraint(equalTo: container.topAnchor),
            wv.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
    }
}

struct ContentView: View {
    @EnvironmentObject var store: ProfileStore
    @EnvironmentObject var cache: WebViewCache
    @State private var showManager = false

    var body: some View {
        VStack(spacing: 0) {
            profileBar
            Divider()
            browserArea
        }
        .sheet(isPresented: $showManager) {
            ProfileManagerView()
                .environmentObject(store)
                .environmentObject(cache)
        }
    }

    private var profileBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.profiles) { p in
                        Button {
                            store.selectedID = p.id
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(p.hasProxy ? Color.orange : Color.green)
                                    .frame(width: 8, height: 8)
                                Text(p.name).font(.subheadline.weight(.semibold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(store.selectedID == p.id ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.15))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
            }
            Button {
                showManager = true
            } label: {
                Image(systemName: "person.2.badge.gearshape")
                    .font(.title3)
                    .padding(.trailing, 10)
            }
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var browserArea: some View {
        if let profile = store.selected {
            BrowserPane(holder: cache.holder(for: profile))
                .id(profile.id)
        } else {
            Text("Chưa có ngăn nào. Bấm nút quản lý để tạo ngăn đầu tiên.")
                .padding()
        }
    }
}

struct BrowserPane: View {
    @ObservedObject var holder: ProfileWebView

    var body: some View {
        VStack(spacing: 0) {
            if holder.isLoading {
                ProgressView(value: holder.progress)
                    .progressViewStyle(.linear)
            }
            WebViewContainer(holder: holder)
            toolbar
        }
    }

    private var toolbar: some View {
        HStack(spacing: 26) {
            Button { holder.webView.goBack() } label: {
                Image(systemName: "chevron.backward")
            }.disabled(!holder.canGoBack)

            Button { holder.webView.goForward() } label: {
                Image(systemName: "chevron.forward")
            }.disabled(!holder.canGoForward)

            Button { holder.webView.reload() } label: {
                Image(systemName: "arrow.clockwise")
            }

            Button { holder.loadHome() } label: {
                Image(systemName: "house")
            }

            Menu {
                Button("Kiểm tra IP ngăn này") { holder.checkIP() }
                Button("Mở trang hiện tại bằng Safari") {
                    if let url = holder.webView.url {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Xoá dữ liệu ngăn này (đăng xuất)", role: .destructive) {
                    holder.clearData { holder.loadHome() }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
        .font(.title3)
        .padding(.vertical, 10)
    }
}

struct ProfileManagerView: View {
    @EnvironmentObject var store: ProfileStore
    @EnvironmentObject var cache: WebViewCache
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Profile?
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.profiles) { p in
                        Button { editing = p } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.name).font(.headline).foregroundStyle(.primary)
                                    Text(p.hasProxy ? "Proxy: \(p.proxyHost):\(p.proxyPort)" : "Đi thẳng (IP nhà)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "pencil").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        for i in offsets {
                            let p = store.profiles[i]
                            cache.evict(profileID: p.id)
                            WKWebsiteDataStore.remove(forIdentifier: p.id) { _ in }
                            store.remove(p)
                        }
                    }
                } footer: {
                    Text("Xoá ngăn sẽ xoá luôn kho đăng nhập của ngăn đó. Sửa proxy xong cần mở lại app để áp dụng cho ngăn.")
                }
            }
            .navigationTitle("Các ngăn tài khoản")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { creating = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $editing) { p in
                ProfileEditorView(profile: p) { updated in
                    store.update(updated)
                    cache.evict(profileID: updated.id)
                }
            }
            .sheet(isPresented: $creating) {
                ProfileEditorView(profile: Profile(name: "Muse \(store.profiles.count + 1)")) { newOne in
                    store.add(newOne)
                }
            }
        }
    }
}

struct ProfileEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Profile
    let onSave: (Profile) -> Void

    init(profile: Profile, onSave: @escaping (Profile) -> Void) {
        _draft = State(initialValue: profile)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Ngăn") {
                    TextField("Tên ngăn", text: $draft.name)
                    TextField("Trang mở đầu", text: $draft.startURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("Đường đi (proxy riêng của ngăn)") {
                    Picker("Kiểu", selection: $draft.proxyKind) {
                        ForEach(ProxyKind.allCases) { kind in
                            Text(kind.label).tag(kind)
                        }
                    }
                    if draft.proxyKind != .none {
                        TextField("Máy chủ proxy (host)", text: $draft.proxyHost)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Cổng (port)", value: $draft.proxyPort, format: .number)
                            .keyboardType(.numberPad)
                        TextField("Tài khoản proxy (nếu có)", text: $draft.proxyUser)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Mật khẩu proxy (nếu có)", text: $draft.proxyPass)
                    }
                }
                Section {
                    Text("Để trống = ngăn này đi thẳng bằng IP nhà. Điền proxy = chỉ ngăn này đi qua proxy, các ngăn khác không bị ảnh hưởng.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(draft.name.isEmpty ? "Ngăn mới" : draft.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
