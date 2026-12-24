import SwiftUI

struct ProfileManagementView: View {
    @ObservedObject var configEngine: ConfigurationEngine
    @ObservedObject var gamepadManager: GamepadManager
    
    @State private var selectedID: UUID?
    @State private var showingNewProfileSheet = false
    
    var body: some View {
        HSplitView {
            // 左侧：配置列表
            VStack(alignment: .leading, spacing: 12) {
                Text("配置文件")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppTheme.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 20)
                
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(configEngine.profiles) { profile in
                            ProfileCard(
                                profile: profile,
                                isSelected: selectedID == profile.id,
                                isActive: configEngine.activeProfileID == profile.id
                            ) {
                                selectedID = profile.id
                            } onActivate: {
                                configEngine.activateProfile(profile)
                            } onDuplicate: {
                                duplicate(profile)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                
                Button(action: { showingNewProfileSheet = true }) {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("新建配置")
                    }
                    .font(.system(size: 14))
                    .foregroundColor(AppTheme.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(AppTheme.inset)
                    .cornerRadius(8)
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.horizontal)
                .padding(.bottom)
            }
            .frame(width: 280)
            .background(AppTheme.surface)
            
            // 右侧：映射编辑
            if let profile = configEngine.profiles.first(where: { $0.id == selectedID }) {
                ProfileDetailView(
                    profile: profile,
                    gamepadManager: gamepadManager,
                    otherProfiles: configEngine.profiles.filter { $0.id != profile.id },
                    onUpdate: { configEngine.saveProfile($0, deferred: $1) },
                    onDuplicate: { duplicate(profile) },
                    onDelete: {
                        if configEngine.deleteProfile(profile) {
                            selectedID = configEngine.activeProfileID ?? configEngine.profiles.first?.id
                        }
                    }
                )
                .id(profile.id)
            } else {
                VStack {
                    Spacer()
                    Text("选择一个配置文件以编辑")
                        .font(.system(size: 16))
                        .foregroundColor(AppTheme.muted)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AppTheme.background)
            }
        }
        .sheet(isPresented: $showingNewProfileSheet) {
            NewProfileSheet(engine: configEngine) { selectedID = $0.id }
        }
        .onAppear {
            if selectedID == nil {
                selectedID = configEngine.activeProfileID ?? configEngine.profiles.first?.id
            }
        }
    }

    private func duplicate(_ profile: Profile) {
        if let copy = configEngine.duplicateProfile(profile) { selectedID = copy.id }
    }
}

struct ProfileCard: View {
    let profile: Profile
    let isSelected: Bool
    let isActive: Bool
    let onSelect: () -> Void
    let onActivate: () -> Void
    let onDuplicate: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // 左侧指示器
            if isActive {
                Rectangle()
                    .fill(AppTheme.accent)
                    .frame(width: 4)
                    .cornerRadius(2)
            } else {
                Color.clear.frame(width: 4)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(profile.name)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(AppTheme.text)
                
                Text((profile.isGlobal ? "全局 · " : "") + "\(profile.mappings.count) 个映射")
                    .font(.system(size: 12))
                    .foregroundColor(AppTheme.muted)
                
                if !profile.appRules.isEmpty {
                    Text(profile.appRules.map { rule in
                        switch rule {
                        case .appName(let name): return name
                        case .bundleID(let id): return id.components(separatedBy: ".").last ?? id
                        }
                    }.joined(separator: ", "))
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.secondary)
                    .lineLimit(1)
                }
            }
            
            Spacer()
            
            if isActive {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(AppTheme.accent)
            }
        }
        .padding(12)
        .background(isSelected ? AppTheme.selection : AppTheme.inset)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? AppTheme.accent.opacity(0.3) : Color.clear, lineWidth: 1)
        )
        .onTapGesture {
            onSelect()
        }
        .contextMenu {
            Button("复制配置", action: onDuplicate)
            Button(isActive ? "当前配置" : "激活此配置") {
                if !isActive {
                    onActivate()
                }
            }
        }
    }
}

struct NewProfileSheet: View {
    @Environment(\.dismiss) var dismiss
    @State private var profileName = ""
    @ObservedObject var engine: ConfigurationEngine
    let onCreate: (Profile) -> Void
    @State private var template: Template = .blank
    @State private var error: String?

    private enum Template: String, CaseIterable {
        case blank = "空白"
        case browser = "浏览器"
        case video = "视频播放器"
        case global = "全局配置"
    }

    private var name: String { profileName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("新建配置")
                .font(.system(size: 18, weight: .semibold))
            Picker("模板", selection: $template) {
                ForEach(Template.allCases.filter { $0 != .global || !engine.profiles.contains(where: \.isGlobal) }, id: \.self) {
                    Text($0.rawValue).tag($0)
                }
            }
            .onChange(of: template) { old, new in
                if name.isEmpty || name == old.rawValue {
                    profileName = new == .blank ? "" : new.rawValue
                }
                error = nil
            }
            TextField("配置名称", text: $profileName)
                .textFieldStyle(.roundedBorder)
            if template == .browser || template == .video {
                Text("模板包含应用匹配规则。已有相同规则时会跳过重复项。")
                    .foregroundColor(AppTheme.secondary)
                    .font(.caption)
            }
            if let error { Text(error).foregroundColor(AppTheme.danger) }
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.escape)
                Button("创建", action: create)
                    .keyboardShortcut(.return)
                    .disabled(name.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 400)
        .background(AppTheme.surface)
    }

    private func create() {
        do {
            var profile: Profile
            switch template {
            case .blank: profile = Profile(name: name, isGlobal: false)
            case .global: profile = DefaultProfiles.makeGlobal()
            case .browser: profile = try DefaultProfiles.load(.browser, excludingRulesIn: engine.profiles)
            case .video: profile = try DefaultProfiles.load(.videoPlayer, excludingRulesIn: engine.profiles)
            }
            profile.name = name
            if engine.saveProfile(profile) {
                onCreate(profile)
                dismiss()
            } else {
                error = engine.message
            }
        } catch {
            self.error = "无法打开模板。\(error.localizedDescription)"
        }
    }
}
