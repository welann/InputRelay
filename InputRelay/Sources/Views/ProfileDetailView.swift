import SwiftUI

struct ProfileDetailView: View {
    var profile: Profile
    @ObservedObject var gamepadManager: GamepadManager
    let otherProfiles: [Profile]
    let onUpdate: (Profile, Bool) -> Bool
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    
    @State private var nameDraft: String?
    @FocusState private var editingName: Bool
    @State private var editorSession: MappingEditorSession?
    @State private var showingDeleteAlert = false
    @State private var showingAppRuleSheet = false

    private struct MappingEditorSession: Identifiable {
        let id = UUID()
        let mapping: ButtonMapping?
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // 标题栏
                HStack {
                    TextField("配置名称", text: Binding(
                        get: { nameDraft ?? profile.name },
                        set: { text in
                            nameDraft = text
                            let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !name.isEmpty, profile.name != name else { return }
                            var updated = profile
                            updated.name = name
                            _ = onUpdate(updated, true)
                        }
                    ))
                        .focused($editingName)
                        .onSubmit { editingName = false }
                        .onChange(of: editingName) { if !editingName { nameDraft = nil } }
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(AppTheme.text)
                        .textFieldStyle(PlainTextFieldStyle())
                    
                    Spacer()
                    
                    Button(action: onDuplicate) {
                        Label("复制配置", systemImage: "doc.on.doc")
                    }
                    .help("复制按键映射和摇杆设置，副本的应用匹配规则留空")

                    Button(action: { showingDeleteAlert = true }) {
                        Image(systemName: "trash")
                            .foregroundColor(AppTheme.danger)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                // 应用匹配规则
                VStack(alignment: .leading, spacing: 12) {
                    Text("应用匹配规则")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppTheme.secondary)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(profile.appRules.indices, id: \.self) { index in
                            HStack {
                                Text(profile.appRules[index].displayString)
                                    .font(.system(size: 13))
                                    .foregroundColor(AppTheme.text)
                                
                                Spacer()
                                
                                Button(action: {
                                    var updated = profile
                                    updated.appRules.remove(at: index)
                                    _ = onUpdate(updated, false)
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(AppTheme.muted)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            .padding(10)
                            .background(AppTheme.inset)
                            .cornerRadius(6)
                        }
                        
                        Button(action: { showingAppRuleSheet = true }) {
                            HStack {
                                Image(systemName: "plus.circle")
                                Text("添加规则")
                            }
                            .font(.system(size: 13))
                            .foregroundColor(AppTheme.accent)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding()
                .background(AppTheme.surface)
                .cornerRadius(12)
                
                // 摇杆设置
                StickSettingsSection(settings: Binding(
                    get: { profile.stickSettings },
                    set: { settings in
                        var updated = profile
                        updated.stickSettings = settings
                        _ = onUpdate(updated, true)
                    }
                ))
                
                // 按键映射列表
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("按键映射")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(AppTheme.secondary)
                        
                        Spacer()
                        
                        Button(action: {
                            editorSession = MappingEditorSession(mapping: nil)
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "plus.circle.fill")
                                Text("添加映射")
                            }
                            .font(.system(size: 13))
                            .foregroundColor(AppTheme.accent)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    
                    if profile.mappings.isEmpty {
                        Text("暂无映射，点击上方按钮添加")
                            .font(.system(size: 13))
                            .foregroundColor(AppTheme.muted)
                            .padding()
                    } else {
                        VStack(spacing: 8) {
                            ForEach(profile.mappings) { mapping in
                                MappingRow(mapping: mapping) {
                                    editorSession = MappingEditorSession(mapping: mapping)
                                } onToggle: {
                                    toggleMapping(mapping)
                                } onDelete: {
                                    deleteMapping(mapping)
                                }
                            }
                        }
                    }
                }
                .padding()
                .background(AppTheme.surface)
                .cornerRadius(12)
            }
            .padding()
        }
        .background(AppTheme.background)
        .sheet(item: $editorSession) { session in
            MappingEditorSheet(
                mapping: session.mapping,
                existingMappings: profile.mappings,
                gamepadManager: gamepadManager,
                onSave: { newMapping, replace in
                    var updated = profile
                    guard updated.storeMapping(newMapping, replacingConflicts: replace) else { return false }
                    return onUpdate(updated, false)
                }
            )
        }
        .sheet(isPresented: $showingAppRuleSheet) {
            AppRuleEditorSheet(existingRules: profile.appRules, otherProfiles: otherProfiles) { rule in
                var updated = profile
                guard updated.addAppRule(rule) else { return false }
                return onUpdate(updated, false)
            }
        }
        .alert("删除配置", isPresented: $showingDeleteAlert) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                onDelete()
            }
        } message: {
            Text("确定要删除配置 \"\(profile.name)\" 吗？此操作不可撤销。")
        }
    }
    
    private func toggleMapping(_ mapping: ButtonMapping) {
        var updated = profile
        if let index = updated.mappings.firstIndex(where: { $0.id == mapping.id }) {
            updated.mappings[index].enabled.toggle()
            _ = onUpdate(updated, false)
        }
    }

    private func deleteMapping(_ mapping: ButtonMapping) {
        var updated = profile
        updated.mappings.removeAll { $0.id == mapping.id }
        _ = onUpdate(updated, false)
    }
}

struct MappingRow: View {
    let mapping: ButtonMapping
    let onEdit: () -> Void
    let onToggle: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // 按键名称
            Text(mapping.button.displayName)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(AppTheme.accent)
                .frame(width: 60, alignment: .leading)
            
            Image(systemName: "arrow.right")
                .font(.system(size: 10))
                .foregroundColor(AppTheme.muted)
            
            // 映射动作
            Text(mapping.action.displayName)
                .font(.system(size: 13))
                .foregroundColor(AppTheme.text)
            
            Spacer()
            
            // 启用/禁用
            Toggle("", isOn: Binding(
                get: { mapping.enabled },
                set: { _ in onToggle() }
            ))
            .toggleStyle(SwitchToggleStyle(tint: AppTheme.accent))
            .labelsHidden()
            
            // 编辑
            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .foregroundColor(AppTheme.secondary)
            }
            .buttonStyle(PlainButtonStyle())
            
            // 删除
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .foregroundColor(AppTheme.danger)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(12)
        .background(AppTheme.inset)
        .cornerRadius(8)
        .opacity(mapping.enabled ? 1.0 : 0.5)
    }
    
}

struct StickSettingsSection: View {
    @Binding var settings: StickSettings
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("摇杆设置")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(AppTheme.secondary)
            
            VStack(spacing: 16) {
                // 左摇杆模式
                HStack {
                    Text("左摇杆")
                        .font(.system(size: 13))
                        .foregroundColor(AppTheme.text)
                        .frame(width: 80, alignment: .leading)
                    
                    Picker("", selection: $settings.leftStickMode) {
                        ForEach([StickSettings.StickMode.mouse, .scroll, .disabled], id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }
                
                // 右摇杆模式
                HStack {
                    Text("右摇杆")
                        .font(.system(size: 13))
                        .foregroundColor(AppTheme.text)
                        .frame(width: 80, alignment: .leading)
                    
                    Picker("", selection: $settings.rightStickMode) {
                        ForEach([StickSettings.StickMode.mouse, .scroll, .disabled], id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }
                
                // 灵敏度
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("灵敏度")
                            .font(.system(size: 13))
                            .foregroundColor(AppTheme.text)
                        Spacer()
                        Text(String(format: "%.1f", settings.sensitivity))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(AppTheme.secondary)
                    }
                    Slider(value: $settings.sensitivity, in: 0.1...5.0, step: 0.1)
                }
                
                // 死区
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("死区")
                            .font(.system(size: 13))
                            .foregroundColor(AppTheme.text)
                        Spacer()
                        Text(String(format: "%.2f", settings.deadzone))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(AppTheme.secondary)
                    }
                    Slider(value: $settings.deadzone, in: 0.0...0.5, step: 0.01)
                }
                
                // 加速曲线
                HStack {
                    Text("加速曲线")
                        .font(.system(size: 13))
                        .foregroundColor(AppTheme.text)
                        .frame(width: 80, alignment: .leading)
                    
                    Picker("", selection: $settings.accelerationCurve) {
                        ForEach(StickSettings.AccelerationCurve.allCases, id: \.self) { curve in
                            Text(curve.rawValue).tag(curve)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }
            }
        }
        .padding()
        .background(AppTheme.surface)
        .cornerRadius(12)
    }
}
