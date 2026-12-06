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
        "int animFast:",
        "int radiusSmall:",
        "int radiusMedium:",
        "int radiusLarge:",
        "int contentMaxWidth:",
    ] {
        assert!(theme.contains(token), "missing {token}");
    }
}

#[test]
fn qml_uses_no_old_theme_tokens() {
    let old = [
        "fg",
        "dim",
        "card",
        "primary",
        "primaryFg",
        "secondary",
        "secondaryFg",
        "tertiary",
        "tertiaryFg",
        "error",
        "errorFg",
        "surfaceVariant",
        "fgVariant",
        "outline",
        "shadow",
        "hoverFg",
        "hoverFill",
        "accentFill",
        "radius",
    ];
    let theme = include_str!("../qml/Theme.qml");
    for name in old {
        assert!(
            !theme.contains(&format!(" {name}:")),
            "Theme.qml declares {name}"
        );
    }
    for entry in std::fs::read_dir(concat!(env!("CARGO_MANIFEST_DIR"), "/qml")).unwrap() {
        let path = entry.unwrap().path();
        let source = std::fs::read_to_string(&path).unwrap();
        for (index, _) in source.match_indices("Theme.") {
            let token: String = source[index + 6..]
                .chars()
                .take_while(|c| c.is_ascii_alphanumeric())
                .collect();
            assert!(
                !old.contains(&token.as_str()),
                "{} uses Theme.{token}",
                path.display()
            );
        }
    }
}

#[test]
fn sidebar_uses_nav_items_with_status_at_bottom() {
    let main = include_str!("../qml/MainWindow.qml");
    assert!(main.contains("color: Theme.sidebar"));
    let nav = main.find("NavItem {").expect("NavItem in sidebar");
    let status = main
        .find("SidebarStatus {")
        .expect("SidebarStatus in sidebar");
    assert!(nav < status, "status must sit below the nav items");
    let item = include_str!("../qml/NavItem.qml");
    for token in [
        "Theme.accentSoft",
        "Theme.accentText",
        "Theme.focusRing",
        "root.visualFocus",
        "Font.DemiBold",
        "Accessible.PageTab",
    ] {
        assert!(item.contains(token), "NavItem lacks {token}");
    }
}
