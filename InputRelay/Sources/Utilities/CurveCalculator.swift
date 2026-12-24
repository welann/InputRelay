/// 将死区以外的幅度重新映射到 0...1，滚动保留方向，鼠标加速由 StickSettings 决定。
enum CurveCalculator {
    static func applyDeadzone(_ value: Float, deadzone: Float) -> Float {
        guard deadzone >= 0, deadzone < 1, abs(value) > deadzone else { return 0 }
        let normalized = (min(abs(value), 1) - deadzone) / (1 - deadzone)
        return value < 0 ? -normalized : normalized
    }
}
