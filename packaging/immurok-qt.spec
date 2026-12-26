%global debug_package %{nil}
%global _lto_cflags %{nil}
%global __cargo_common_opts %{__cargo_common_opts} --locked

Name:           immurok-qt
Version:        0.2.33
Release:        1%{?dist}
Summary:        Qt settings app and auth dialog for the immurok fingerprint key

License:        Apache-2.0
URL:            https://github.com/lacamar/%{name}
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  cargo-rpm-macros
BuildRequires:  gcc-c++
BuildRequires:  lld
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  dbus-daemon
BuildRequires:  desktop-file-utils

Requires:       immurok
Requires(posttrans): systemd
Requires(posttrans): util-linux
Requires(posttrans): gawk
Requires(posttrans): grep
Requires:       qt6-qtdeclarative
Requires:       qt6-qtwayland
Provides:       immurok-gui = %{version}-%{release}
Obsoletes:      immurok-gui < 0.9.4-4

%description
Qt 6 settings app, setup wizard, quick-fill panel and fingerprint auth dialog
for the immurok fingerprint key, themed from the noctalia shell palette.

%prep
%autosetup
%cargo_prep -N
sed -i '/^offline = true$/d' .cargo/config.toml

%build
%cargo_build

%install
install -Dm755 target/rpm/immurok-gui target/rpm/immurok-auth-dialog -t %{buildroot}%{_bindir}
install -Dm755 packaging/immurok-gui-restart -t %{buildroot}%{_libexecdir}/%{name}
desktop-file-install --dir=%{buildroot}%{_datadir}/applications packaging/com.immurok.Settings.desktop
install -Dm644 packaging/com.immurok.Settings.service -t %{buildroot}%{_datadir}/dbus-1/services
install -Dm644 packaging/com.immurok.Settings.autostart.desktop \
    %{buildroot}%{_sysconfdir}/xdg/autostart/com.immurok.Settings.desktop
for d in packaging/icons/hicolor/*/apps; do
    install -Dm644 $d/com.immurok.Settings.png -t %{buildroot}%{_datadir}/icons/hicolor/$(basename $(dirname $d))/apps
done

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/com.immurok.Settings.desktop
%cargo_test

%posttrans
%{_libexecdir}/%{name}/immurok-gui-restart

%files
%license LICENSE
%doc README.md
%{_bindir}/immurok-gui
%{_bindir}/immurok-auth-dialog
%{_libexecdir}/%{name}/
%{_datadir}/applications/com.immurok.Settings.desktop
%{_datadir}/dbus-1/services/com.immurok.Settings.service
%config(noreplace) %{_sysconfdir}/xdg/autostart/com.immurok.Settings.desktop
%{_datadir}/icons/hicolor/*/apps/com.immurok.Settings.png

%changelog
* Sat Dec 26 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.33-1
- immurok-auth-dialog exits 3 instead of aborting when Qt finds no display, so the session agent no lo

* Fri Dec 25 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.32-1
- Updated js-sys 0.3.108, rustix 1.1.7, thiserror and thiserror-impl 2.0.24, uuid 1.30.0 and the wasm-
- windows-sys 0.61.2 entries kept
- js-sys adds a lock-only tokio 1.55.0 entry for Emscripten
- rustix 1.1.7 was reverted in 9061afc without a stated reason

* Thu Dec 24 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.31-1
- Live enroll, rename and delete passed on the IK-1
- device state restored. Fixed touch timeout shown as mismatch. Intermittent stale slot after delete (

* Wed Dec 23 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.30-1
- Update rustix 1.1.6 -> 1.1.7 in Cargo.lock
- windows-sys 0.61.2 pins kept
- lint and test pass

* Tue Dec 22 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.29-1
- Restored escaped macros in the spec changelog and the rpmspec parse test
- the spec did not parse at HEAD, which blocked COPR builds of 0.2.27 and 0.2.28. Lint, tests and a lo
- do not revert the spec fix for that

* Tue Dec 22 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.28-1
- Removed AuthDialogEnd, auth_exit_code and the auth_exit op
- QML exits 1 directly with the shown guard kept, Rust exits 0
- added integration tests for early close and SIGTERM

* Tue Dec 22 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.27-1
- Updated async-io 2.7.0, cc 1.15.0, libc 0.2.192, ordered-stream 0.2.1 and smallvec 1.16.7 in Cargo.l
- lint and tests pass

* Tue Dec 22 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.26-1
- Escaped RPM macros in the spec changelog, which broke spec parsing
- added an rpmspec parse test. Lint, tests and a local SRPM build pass
- COPR not rebuilt

* Tue Dec 22 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.25-1
- Dropped aarch64-only anda-srpm-macros from the spec
- stock %%cargo_prep -N with --locked fixes the x86_64 COPR dependency failure. Lint, tests and local a
- COPR not rebuilt. The host smoke install will fail until Qt 6.11.2 is upgraded to 6.12, which noctal
- do not revert the spec fix for that

* Tue Dec 22 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.24-1
- Removed the stale-instance retire path and org.gtk.Actions from src/dbus.rs
- immurok-gui-restart now uses org.freedesktop.Application.ActivateAction
- added a resident-instance test on a private bus and BuildRequires dbus-daemon. RPM build not run

* Mon Dec 21 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.23-1
- Spec again drops anda-srpm-macros (aarch64-only in lacamar/arm64-misc), which failed fedora-44-x86_6
- tree is the same as 0.2.22, which built on all 8 chroots

* Mon Dec 21 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.22-1
- COPR x86_64 chroots failed: anda-srpm-macros exists in COPR for aarch64 only. Spec now uses stock %%c

* Sun Dec 20 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.21-1
- Cargo.lock redone with per-crate cargo update --precise for exactly the 13 listed crates (cc 1.14.0)
- no extra bumps
- lint and tests pass

* Sun Dec 20 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.20-1
- Vendor crates into Source1 and use stock %%cargo_prep -N
- drop anda-srpm-macros (missing for fedora-44-x86_64 in COPR). Offline local rpmbuild -bb with %%check
- just lint/test pass. Unlink-dialog work already on main in baa7adf

* Sun Dec 20 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.19-1
- Unlink dialog warns of the factory reset when the other slot is empty, unknown or the device is offl

* Thu Dec 17 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.18-2
- Rebuild for Qt 6.12

* Fri Dec 11 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.18-1
- Cargo.lock now has only the 10 listed semver bumps
- windows-sys refs restored to 0.61.2, unicode-width 0.2.3 kept
- --locked consistent
- lint and tests pass

* Thu Dec 10 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.17-1
- Merged pam_error_text into pam_error_json (single PamError match, one ERROR-line filter)
- added 4 unit tests
- lint and test pass

* Thu Dec 10 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.16-1
- Removed dead WRAPPERS prefix-strip loop from friendly()
- map(raw) covers wrapped errors via contains

* Tue Dec 08 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.15-1
- Bumped getrandom 0.4.4, r-efi 7.2.0, serde_json 1.0.157 in Cargo.lock
- lint and tests pass

* Mon Dec 07 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.14-1
- Lock-screen row reports touch unlock through logind

* Mon Dec 07 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.13-1
- Page title in content header
- App name in sidebar
- Status dot in sidebar status
- Version in menu

* Sun Dec 06 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.12-1
- Bumped async-process 2.6.0, async-signal 0.2.15, memchr 2.8.4, serde_json 1.0.156, signal-hook-regis

* Sun Dec 06 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.11-1
- Update which 8.0.6 -> 8.0.7 in Cargo.lock

* Sun Dec 06 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.10-1
- Sidebar restyled in software-factory style: new NavItem (accent-soft selection, focus ring, DemiBold
- Txt/SettingRow untouched

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.9-1
- Restart resident immurok-gui after upgrade
- Share XDG config path helper

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.8-1
- Replaced old Theme tokens across qml/ with software-factory names, deleted old names from Theme.qml,

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.7-1
- Removed OutputChoice, portal_restore_token, x11_hotkey and lines_to_drop
- no other program uses gui.json because upstream immurok-gui is excluded from the package build
- added a test that old files load and lose the removed keys on save

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.6-1
- Updated async-task, cc, find-msvc-tools, polling, rustls in Cargo.lock
- lint and tests pass

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.5-1
- Restyled AuthDialog: pulse-ring indicator replaces BusyIndicator, MonoBlock-style command block, Met

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.4-1
- Restyled ToastHost, StatusLine and QuickFill in software-factory style
- added the tokens they need
- added toast, quickfill and setup-bluetooth grab scenes

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.3-1
- Restyled Group, Card, SettingRow, HintCard and PageScroll after the software-factory components. Gro

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.2-1
- Modal base restyled as software-factory sheet (scrim, radiusLarge, dark-only border, scale-in)
- right-aligned 10px button rows in all modals
- grab test covers all modal scenes

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.1-1
- Btn no longer overrides caller padding
- side spacing moved into the default content width. Firmware label and Add Fingerprint card layout re

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.2.0-1
- Lock-screen row on PAM page reports noctalia PAM service (login) and pam_immurok presence
- pure detection in logic.rs with tests
- daemon/helper follow-up in bead notes

* Sat Dec 05 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.6-1
- Auth dialog exit codes hardened: pure auth_exit_code in cli.rs, a close before the first frame is ig

* Fri Dec 04 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.5-1
- System theme follows portal color-scheme
- Ignore colors.json of the other scheme

* Fri Dec 04 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.4-1
- Add System/Light/Dark theme menu
- Fix sidebar status text wrap
- Fix wizard step title overlap

* Fri Dec 04 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.3-1
- Moved animation phase math to Illustration.qml and the cache_changed comparison to KeysPage.qml
- removed the Rust phases/cache_changed ops and their tests

* Fri Dec 04 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.2-1
- Moved key filtering from Rust filter.rs/filter_keys op to JS in QuickFill.qml
- lint and tests pass

* Wed Dec 02 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.1-2
- Require qt6-qtwayland

* Wed Dec 02 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.1-1
- Reject missing slot and index args

* Wed Dec 02 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.0-3
- Build with lld

* Wed Dec 02 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.0-2
- Disable C++ LTO

* Wed Dec 02 2026 Lachlan Marie <lchlnm@pm.me> - 0.1.0-1
- Initial package
