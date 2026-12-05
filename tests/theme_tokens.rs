#[test]
fn theme_declares_software_factory_tokens() {
    let theme = include_str!("../qml/Theme.qml");
    for token in [
        "color background:",
        "color sidebar:",
        "color surface:",
        "color surfaceSunken:",
        "color border:",
        "color textPrimary:",
        "color textSecondary:",
        "color accent:",
        "color accentSoft:",
        "color accentText:",
        "color focusRing:",
        "color hover:",
        "color chipBackground:",
        "color scrim:",
        "color danger:",
        "color dangerSoft:",
        "function tone(t)",
        "int radiusSmall:",
        "int radiusMedium:",
        "int radiusLarge:",
        "int contentMaxWidth:",
    ] {
        assert!(theme.contains(token), "missing {token}");
    }
}
