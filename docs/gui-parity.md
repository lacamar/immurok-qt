# GUI parity contract

Behaviour of immurok-qt 0.2.33 (client crates v0.9.4) that a port must keep.

## Test column

- `file::name`: automated test
- `live: file::name`: ignored test that needs the device or polkit
- `manual: file`: recorded manual run
- `render: scene`: `tests/grab_scenes.rs::restyled_scenes_render_without_qml_warnings` draws the scene only; no behaviour check
- `none`: no test

## Windows and pages

| Item | Behaviour | Test |
|------|-----------|------|
| Main window (`MainWindow.qml`) | Title `immurok app v<version>`; 900×620, minimum 640×420; sidebar 236 px; six pages; refuses close during a firmware update and shows a toast | render: device |
| Sidebar nav | Device, Features, Keys, Fingerprints, PAM, Logs | render: device |
| Sidebar status (`SidebarStatus.qml`) | Device name or `immurok`; Bluetooth and link text; status dot; battery bar when connected; firmware button | render: device |
| Connection parameters popup | Opens from the firmware button; rich text from `conn_params`; escaped error text | none |
| Page menu | Version (disabled), Setup Wizard…, Theme System/Light/Dark, Quit | none |
| Device page | Two Hosts group and Firmware group | render: device |
| Features page | Five toggles: sudo, polkit, screen, lock, ssh | render: features |
| Keys page | OTP, API, SSH groups with count and capacity | render: keys, keys-sample |
| Fingerprints page | Loading, disconnected and card views | render: fingerprints |
| PAM page | Daemon isolation, PAM services, noctalia lock screen | render: pam |
| Logs page | State chip, Jump to latest, Reconnect, monospace list | render: logs, logs-sample |
| Setup wizard (`SetupWizard.qml`) | Window `immurok Setup` 720×540; step list; Later, Back, Next/Skip This Step/Done | render: setup-welcome |
| Wizard step welcome | Feature list and hint | render: setup-welcome |
| Wizard step install | Daemon-down text with `sudo systemctl start immurok-daemon`, or Install PAM Hooks | none |
| Wizard step bluetooth | Illustration, Open Bluetooth Settings, status line | render: setup-bluetooth |
| Wizard step link | Link This Computer, status line | none |
| Wizard step fingerprint | Start Enrollment, status line | none |
| Wizard step finish | Four check rows | none |
| Quick-fill (`QuickFill.qml`) | Frameless dialog, 480 px wide, title `immurok quick-fill`; search, list, touch countdown, error line | render: quickfill |
| Auth dialog (`AuthDialog.qml`) | Title `immurok`; fixed size; normal and agent mode; selectable command block; agent countdown bar (warning ≤50 %, danger ≤25 %); Cancel | `tests/auth_dialog.rs::auth_dialog_renders_without_qml_warnings` |
| Shared widgets | `AppWindow`, `Modal`, `PageScroll`, `Group`, `Card`, `HintCard`, `SettingRow`, `NavItem`, `Btn`, `Toggle`, `Chip`, `StatusDot`, `StatusLine`, `Bar`, `Ring`, `Icon`, `Icons`, `Illustration`, `Txt` (`.qml`); `Rpc.qml` is the call, stream and result router | render: all scenes |

## Dialogs and overlays

| Dialog | Behaviour | Test |
|--------|-----------|------|
| `ConfirmModal` | Confirm (Cancel + action, optional danger) or notice (Close); only modal that Escape or a scrim click dismisses | render: confirm |
| `GateModal` | Touch ring (30 s), hint, Cancel; holds 300 ms on success, 1500 ms on error | render: gate |
| `EnrollModal` | Gate stage, guide stage, step hint, arrow, captured bar, shake on overlap, error with Close | render: enroll-gate, enroll-guide, enroll-failed |
| `KeyAddModal` | Name, Service (OTP), Secret/Value with reveal, Import from file… (OTP, SSH), primary button | render: keyadd-otp, keyadd-api, keyadd-ssh |
| File dialog | `Choose a private key file` or `Choose an OTP export (andOTP .json or otpauth .csv)` | none |
| `LinkGuideModal` | One or two steps, illustration, footer, failure text with Close | render: link-first, link-second, link-ecdh, link-failed |
| `ToastHost` | Stacked bottom toasts, 3 s default, accessible alert | render: toast |

## Actions

### Device page

| Action | Behaviour | Test |
|--------|-----------|------|
| Unlink this computer | Confirm with prompt from `poll`; then `unlink`; toast 3 s for `Unlinked`, else 8 s | `tests/unlink.rs::unlink_dialog_warns_unless_another_host_is_linked`, `tests/unlink.rs::unlink_reports_each_daemon_outcome` |
| Link This Computer | Link guide; toast `Linked` or `Linking failed` | none |
| Unlink other host | Confirm, gate, `unbind` | none |
| Check firmware (refresh) | `fw_check` forced | live: `tests/live_firmware.rs::live_device_updates_firmware_and_keeps_state` |
| Update firmware | `fw_update` stream; progress bar; `Do not power off the device.`; success toasts `Firmware updated`; failure shows `Could not check: <error>`; needs battery ≥30 %; 60 s reboot wait (client crate) | live: `tests/live_firmware.rs::live_device_updates_firmware_and_keeps_state` |

### Features, Keys, Fingerprints

| Action | Behaviour | Test |
|--------|-----------|------|
| Toggle a feature | One write at a time; reverts and toasts on failure | `tests/settings.rs::set_setting_toggles_each_key` (op only) |
| Add OTP / API / SSH | Toast `<label> '<name>' added`; reload after 500 ms; toast if disconnected; full file import toasts `OTP '<n> entries' added` | live: `tests/live_keys.rs::live_device_adds_imports_and_deletes_keys` (ops only) |
| Get code (OTP) | Show `123 456` for 30 s, with copy button | live: same (op only) |
| Show (API) | Toast `name: value` for 30 s | live: same (op only) |
| Copy public key (SSH) | Clipboard and toast; no touch | none |
| Delete key | Confirm, 30 s touch toast, `key_delete` | live: same (op only) |
| Add fingerprint / switch fingerprint | Extra confirm if any finger exists; enroll modal; switch is slot 5 and needs two-host support | live: `tests/live_fingerprints.rs::live_device_enrolls_renames_and_deletes_a_fingerprint` (ops only) |
| Delete fingerprint | Confirm, gate, `fp_delete`, `gui_forget` | live: same (ops only) |
| Rename fingerprint | Click the name; Enter saves; Escape or focus loss cancels; not for slot 5 | live: same, `src/settings_store.rs::fingerprint_names` |
| Test fingerprint | Gate; `Fingerprint matched` or `No match` | none |
| Refresh fingerprints | `fp_list` | none |

### PAM, Logs, menu, wizard, quick-fill

| Action | Behaviour | Test |
|--------|-----------|------|
| Install / Remove / Repair | `pam_run`; toasts; notice for missing agent or helper; reload | live: `tests/live_pam.rs::live_pam_remove_and_install` (ops only) |
| Refresh PAM | `pam_snapshot` | live: same |
| Reconnect logs, Jump to latest | New stream; follow resumes | none |
| Set theme | Save to `gui.json` and repaint | none (`src/theme.rs::mode_names_roundtrip` covers names only) |
| Setup Wizard…, Quit | `actionRequested` to `Main.qml` | none |
| Wizard Install PAM Hooks, Link, Start Enrollment, Open Bluetooth Settings | See commands below | none |
| Wizard step list click | Jump to that step and pause auto-advance | none |
| Wizard Later / Done | `gui_complete`, close | none |
| Quick-fill pick | OTP/API: touch, then copy; SSH: copy at once | none |
| Auth Cancel / close | Exit 1 | `tests/auth_dialog.rs::auth_dialog_cancel_and_close_exit_one`, manual: `docs/live-test-agent-cancel.md` |

## Ops (`Rpc.call` → `ops::run`)

Replies are JSON; errors are strings. Each call runs on its own thread.

| Op | Daemon commands | Notes | Test |
|----|-----------------|-------|------|
| `poll` | `STATUS`, `GET:SETTINGS`, `PAIR:STATUS`, `SLOT:STATUS` if connected | `down`, `error`, `status`, `paired`, `settings`, `slots`, `unlink` | `tests/settings.rs::set_setting_toggles_each_key` (`settings` only) |
| `set_setting` | `SET:<UNLOCK_SUDO\|UNLOCK_POLKIT\|UNLOCK_SCREEN\|LOCK_SCREEN\|SSH_TAKEOVER>:<0\|1>` | keys `sudo`, `polkit`, `screen`, `lock`, `ssh`; `unknown setting <x>` | `tests/settings.rs::set_setting_toggles_each_key`, live: `tests/live_settings.rs::live_daemon_toggles_each_setting` |
| `conn_params` | `GET:CONN_PARAMS` | `markup` | `src/logic.rs::markup_states_verdict` |
| `unlink` | `SLOT:CLEAR` | Success clears names and `setup_completed` | `tests/unlink.rs::unlink_reports_each_daemon_outcome` (reply only; clearing untested) |
| `unbind` | `SLOT:CLEAR:<n>` | gated | none |
| `slot_status` | `SLOT:STATUS` | no QML caller | none |
| `second_host` | `SLOT:STATUS` | bool | `src/logic.rs::second_host_when_other_slot_taken_and_active_empty`, `first_host_when_device_empty_or_unsupported`, `re_link_on_own_bound_slot_is_not_second_host` |
| `pair_start` | `PAIR:START` (150 s) | success is `OK:PAIRED` | none |
| `pair_progress` | `PAIR:PROGRESS` | `IDLE`, `WAIT_FP`, `WAIT_BUTTON`, `ECDH`, `DONE`, `FAILED` | none |
| `pair_failure` | `GET:CONN_PARAMS` | args `raw`, `second_host` | `src/logic.rs::short_supervision_timeout_advises_reconnect` |
| `keys_list` | `KEY:CACHE:ssh`, `KEY:CACHE:names` | `entries`, `capacity`; works offline | live: `tests/live_keys.rs::live_device_adds_imports_and_deletes_keys` |
| `key_get` | `GET:otp:<name>` or `GET:api:<name>` | category `otp`, else `api` path | live: same |
| `key_delete` | `KEY:DELETE:<ssh\|otp\|api>:<index>` | category `ssh`, `otp`, `api`; `unknown key category <x>` | live: same (not the category error) |
| `key_generate_ssh` | `KEY:GENERATE:<hex>` | | live: same |
| `key_import_ssh` | `KEY:IMPORT:<hex>` | reads `path`; `Cannot read file: <e>` | live: same (not the read error) |
| `key_add_otp` | `KEY:OTP_IMPORT:<hex>` | rejects bad or empty base32; `Secret too long: …` | live: same (not the rejection) |
| `key_add_api` | `KEY:API_IMPORT:<hex>` | client crate rejects empty or too long values (`Value cannot be empty.`, `Value too long: …`) | live: same |
| `otp_import_read` | `KEY:CACHE:ssh`, `KEY:CACHE:names` | `count`, `skipped`; rejects more entries than free OTP slots | live: same (not the limit) |
| `cancel_gate` | `GATE:CANCEL` | | none |
| `fp_list` | `FP:LIST`, `SLOT:STATUS` | `bitmap`, `hosts_supported` | live: `tests/live_fingerprints.rs::live_device_enrolls_renames_and_deletes_a_fingerprint` |
| `fp_delete` | `FP:DELETE:<slot>` | gated; missing slot is an error | live: same (not the missing slot) |
| `fp_verify` | `FP:VERIFY` | `OK:MATCH` / `OK:NO_MATCH` | none |
| `fw_check` | `STATUS` | HTTPS manifest, cached 24 h unless forced; resumes an interrupted two-hop update from `pending.json` without the manifest; keeps the plan for `fw_update` | live: `tests/live_firmware.rs::live_device_updates_firmware_and_keeps_state` |
| `pam_snapshot` | `GET:SETTINGS`, `GET:INFO` | reads `/etc/pam.d`; `services`, `isolated`, `to_repair`, `lock_screen` | live: `tests/live_pam.rs::live_pam_remove_and_install` (`services` only) |
| `pam_run` | none; `pkexec` helper | `ok`, `toasts`, `dialog`, `message` | live: same |
| `wizard_probe` | `STATUS`, `PAIR:STATUS`, `GET:SETTINGS` | snapshot | none |
| `wizard_fp` | `FP:LIST` | bitmap or null | none |
| `open_bluetooth` | none | starts a settings app | `src/logic.rs::bluetooth_settings_prefers_the_running_desktop` (order only) |
| `notify` | none | returns the notification id | none (live fingerprint test calls it, ignores failures) |
| `notify_close` | none | | none |
| other | none | `unknown op <x>` | none |

`DaemonClient` uses a 60 s read timeout and a 5 s write timeout. Gated commands use 40 s.

## Streams (`Rpc.stream` → `ops::run_stream`)

| Stream | Daemon commands | Events → result | Test |
|--------|-----------------|-----------------|------|
| `enroll` | `FP:ENROLL:<slot>`, `FP:STATUS` every 150 ms, `FP:LIST`, `FP:ENROLL_CANCEL` | `gate`, `started`, `step`, `lift`, `overlap`, `processing`, `complete`, `cancelled`, `failed` → null | live: `tests/live_fingerprints.rs::live_device_enrolls_renames_and_deletes_a_fingerprint` |
| `fw_update` | `STATUS`, `OTA:INFO`, `OTA:ERASE`, `OTA:HEADER`, `OTA:WRITE`, `OTA:END`, `OTA:VERSION` | `stage`, `fraction`, `hop`, `hops` → `version`, `outdated`; `Nothing to update` | live: `tests/live_firmware.rs::live_device_updates_firmware_and_keeps_state` |
| `otp_import` | `KEY:OTP_IMPORT` per entry | `index`, `total`, `name` → `imported`, `total`, `error`; stops at first error or cancel | live: `tests/live_keys.rs::live_device_adds_imports_and_deletes_keys` (one entry) |
| `logs` | `SUBSCRIBE:LOG`, `GET:INFO` | `live` (`badge`), `lines` (`text`, `level`; batch ≤1000) → null | `src/logic.rs::classifies_like_the_tui`, `live_badge_names_the_mode` (helpers only) |
| other | none | `unknown stream <x>` | none |

- `Rpc.stop(id)`: sets the cancel flag and shuts down the log socket; for `enroll` also sends `FP:ENROLL_CANCEL`. Test: none
- Enroll failure messages: disconnected → reconnect text; `FP-gate` → friendly text; other → `Enrollment failed. Please try again.`; `FP-gate cancelled` → `cancelled`. Test: none

## Local ops (`Rpc.local` / `Backend.local` → `backend::local_op`)

Synchronous on the UI thread.

| Op | Behaviour | Test |
|----|-----------|------|
| `friendly` | Daemon error → user text | `src/errors.rs::gate_outcomes`, `plain_codes`, `unknown_passes_through_with_wrapper` |
| `gui_get` | `names` for slots 0–5, `setup_completed` | live: `tests/live_fingerprints.rs::live_device_enrolls_renames_and_deletes_a_fingerprint` (`names` only) |
| `gui_rename` | Trim and save; returns `name`, `error` | live: same, `src/settings_store.rs::fingerprint_names` |
| `gui_forget` | Remove one name | live: same |
| `gui_complete` | Set `setup_completed` | none |
| `wizard_derive` | `steps`, `initial`, `complete`, `skippable`, `linked`, `fingerprints` | `src/logic.rs::install_step_only_when_something_is_wrong`, `fresh_machine_opens_on_welcome`, `resumes_at_first_unfinished_step`, `daemon_down_is_not_skippable` |
| `fp_slots` | `auth`, `switch`, `first_free`, `any`, `switch_slot` | live: same (`first_free` only) |
| `fw_updating` | True during `fw_update` | live: `tests/live_firmware.rs::live_device_updates_firmware_and_keeps_state` (false after update only) |
| `service` | True for `--gapplication-service` | none |
| `auth_args` | Parsed auth dialog options | `src/cli.rs::auth_args_agent_mode` |
| `env` | Reads only `IMMUROK_QT_*` | none |
| `version` | Package version | none |
| `log` | `immurok-qt: <text>` to stderr | `tests/unlink.rs::unlink_dialog_warns_unless_another_host_is_linked` |
| `otpauth_parse` | `name`, `service`, `secret`, or unsupported error | none |
| `clipboard_set` | Set clipboard text | none |
| `clipboard_get` | Read clipboard text | none |
| other | null | none |

Other `Backend` members: `pending()` drains queued actions; signals `result`, `streamed`, `activation`. Test: `tests/resident_instance.rs::replaced_resident_serves_launches_until_application_retire_action`.

## D-Bus

| Item | Behaviour | Test |
|------|-----------|------|
| Name `com.immurok.Settings`, path `/com/immurok/Settings` | Claimed with `DoNotQueue`; on other errors the app still starts | `tests/resident_instance.rs::replaced_resident_serves_launches_until_application_retire_action` |
| Interface `org.freedesktop.Application` | `Activate` and `Open` → `show`; `ActivateAction` | same (`retire` only) |
| Actions `show`, `setup`, `quick-fill`, `quit`, `retire` | Other names are ignored | same (`retire` only) |
| Forward to running instance | no flag → `Activate`; `--quick-fill`, `--setup` → `ActivateAction`; service → nothing; then exit 0 | same (launch exits 0 and resident lives; delivery not checked) |
| No `org.gtk.Actions` | | same |
| `org.freedesktop.Notifications` | `Notify`: app `immurok`, replaces 0, icon `com.immurok.Settings`, summary `immurok`, no actions, 5000 ms; `CloseNotification` | none |
| `org.freedesktop.portal.Settings` | See Theme | none |
| `data` for activation | `packaging/com.immurok.Settings.service`, `.desktop` (`DBusActivatable`), autostart with `--gapplication-service` | none (spec `desktop-file-validate` checks the `.desktop` file) |
| `packaging/immurok-gui-restart` | Post-upgrade, per user that owns the name: `retire`, wait up to 3 s; `StartServiceByName` only if the name is free | none |

## Lifecycle

| Rule | Test |
|------|------|
| Exit 400 ms after all windows hide and quick-fill holds no value; not in service mode | none |
| `quit`: close windows if service or firmware update; else exit | none |
| `retire`: ignored during firmware update; else exit | `tests/resident_instance.rs::replaced_resident_serves_launches_until_application_retire_action` (idle only) |
| First `show` opens the wizard if `setup_completed` is false | none |
| Hiding a window cancels its gate and enroll, rejects its confirm, closes an idle key-add modal | none |
| Launch serves even if the resident binary was replaced | `tests/resident_instance.rs::replaced_resident_serves_launches_until_application_retire_action` |
| App ids `com.immurok.Settings`, `com.immurok.auth-dialog`; window icon; Fusion style; no quit on last window closed | none |

## CLI

| Binary | Option | Behaviour | Test |
|--------|--------|-----------|------|
| `immurok-gui` | (none) | Main window | `src/cli.rs::no_args_is_main` |
| | `--quick-fill` | Quick-fill; wins at once | `src/cli.rs::quick_fill_flag`, `quick_fill_wins_over_service` |
| | `--setup` | Wizard; wins at once | `src/cli.rs::setup_flag` |
| | `--gapplication-service` | Resident, no window | `src/cli.rs::service_flag` |
| | other | Ignored | none |
| `immurok-auth-dialog` | `--agent` | Agent mode | `src/cli.rs::auth_args_agent_mode` |
| | `--command X`, `--command=X` | Shown in agent mode only, one line, 300 chars | `src/cli.rs::auth_args_equals_form_and_timeout_floor` (parse only) |
| | `--timeout N`, `--timeout=N` | Default 30, minimum 1, invalid → 30 | `src/cli.rs::auth_args_default_to_generic_prompt`, `auth_args_equals_form_and_timeout_floor` |

## Environment variables

| Variable | Use | Test |
|----------|-----|------|
| `IMMUROK_QT_GRAB` | Save a PNG and exit; GUI also skips D-Bus, first-run wizard, auto-exit, wizard refresh, quick-fill focus close | `tests/auth_dialog.rs::auth_dialog_renders_without_qml_warnings` |
| `IMMUROK_QT_GRAB_SCENE` | Scene, default `device`: page names, `setup-<step>`, `confirm`, `gate`, `enroll-{gate,guide,failed}`, `keyadd-{otp,api,ssh}`, `link-{first,second,ecdh,failed}`, `toast`, `keys-sample`, `logs-sample`, `firmware-updating`, `unlink`, `quickfill` | render: see Windows |
| `IMMUROK_QT_GRAB_DELAY` | Override settle time in ms | none |
| `IMMUROK_QT_NO_DBUS` | Skip single-instance claim | none |
| `IMMUROK_QT_AUTH_TEST` | `close`, `early-close`, other → Cancel | `tests/auth_dialog.rs::auth_dialog_cancel_and_close_exit_one`, `auth_dialog_ignores_close_before_first_frame` |
| `IMMUROK_SOCKET` | Daemon socket, default `/run/immurok/pam.sock` (client crate) | `tests/settings.rs::set_setting_toggles_each_key` |
| `IMMUROK_RUNTIME_DIR`, `RUNTIME_DIRECTORY` | Socket directory (client crate) | none |
| `IMMUROK_FW_MANIFEST_URL` | Default `https://immurok.com/fw/manifest.json` (client crate) | none |
| `NOCTALIA_PAM_SERVICE` | Lock-screen PAM service; else first of `login`, `system-auth`, `common-auth` | `src/logic.rs::noctalia_service_prefers_env_then_first_existing_file` |
| `XDG_CONFIG_HOME` | Used if absolute, else `$HOME/.config` | none |
| `XDG_CURRENT_DESKTOP` | Bluetooth app order | none |
| `HOME`, `PATH` | Config, firmware store, program lookup | none |

## Exit codes and signals

| Binary | Case | Result | Test |
|--------|------|--------|------|
| auth dialog | Cancel or close | 1 | `tests/auth_dialog.rs::auth_dialog_cancel_and_close_exit_one` |
| | Close before the first frame | ignored | `tests/auth_dialog.rs::auth_dialog_ignores_close_before_first_frame` |
| | `SIGTERM` (caller approved or gave up) | 0 | `tests/auth_dialog.rs::auth_dialog_exits_zero_on_sigterm` |
| | No display (`SIGABRT` during Qt start) | 3 | `tests/auth_dialog.rs::auth_dialog_exits_three_without_display` |
| | Grab saved / not saved | 0 / 3 | `tests/auth_dialog.rs::auth_dialog_renders_without_qml_warnings` (0 only) |
| GUI | Forwarded to resident | 0 | same: `tests/resident_instance.rs::replaced_resident_serves_launches_until_application_retire_action` (exit status only) |
| | Grab saved / not saved | 0 / 3 | render (0 only) |
| | Signals | default | none |

## Auth dialog results

- The dialog reads no sensor and returns no approval by itself. The caller authenticates and ends the dialog with `SIGTERM`.
- `immurok-session-agent` sends `UI:CANCEL` for every dialog exit other than 0, signal death included, so a panic or crash rejects the request. Exit 1 is user reject; exit 3 is cannot show. Test: none
- A rejected request makes `imk` exit 77: manual: `docs/live-test-agent-cancel.md`.
- The countdown is visual. At 0 the dialog stays open.

## Settings file

`$XDG_CONFIG_HOME/immurok/gui.json`

```json
{
  "fingerprint_names": { "0": "Right thumb" },
  "setup_completed": true,
  "theme": "system"
}
```

| Rule | Test |
|------|------|
| Missing → defaults (`theme` `system`, `light`, `dark`) | `src/settings_store.rs::defaults_when_missing`, `theme_mode_serializes_lowercase` |
| Corrupt → defaults | `src/settings_store.rs::corrupt_file_falls_back_to_default` |
| Mode 0600, parents created | `src/settings_store.rs::roundtrip_and_mode_0600` |
| Atomic write through `gui.json.tmp` | none |
| Unknown and legacy fields ignored, dropped on save | `src/settings_store.rs::unknown_fields_are_ignored_and_missing_ones_default`, `legacy_fields_load_and_are_dropped_on_save` |
| Default name `Finger <slot+1>`; slot 5 is `Switch Host`, not stored; empty name removes | `src/settings_store.rs::fingerprint_names` |

Firmware cache and resume state: `~/.immurok/fwupdate/` (client crate).

## Theme and portal watching

| Rule | Test |
|------|------|
| Palette file `$XDG_CONFIG_HOME/noctalia/colors.json`, 16 `m*` keys, `#rrggbb` or 8 hex digits (QML reads `#aarrggbb`; the brightness check reads the first six as RGB); invalid values use the built-in palette | `src/theme.rs::system_file_overrides_valid_keys_only`, `corrupt_file_uses_system_scheme` |
| File used in `system` mode only | `src/theme.rs::explicit_mode_ignores_file_and_system` |
| File ignored if `mSurface` brightness differs from the system scheme | `src/theme.rs::system_ignores_file_with_other_scheme` |
| No file → built-in dark or light | `src/theme.rs::system_without_file_follows_system_scheme` |
| Watch the noctalia directory and its parent; 80 ms debounce; reload live | none |
| Portal `org.freedesktop.portal.Desktop` `/org/freedesktop/portal/desktop`: `ReadOne` and `SettingChanged` for `org.freedesktop.appearance` `color-scheme`; 1 dark, 2 light | none |
| Fallback to Qt `styleHints.colorScheme` | none |
| `Theme.qml` derives border, sidebar, accent and state colours and radii | none |

## External commands

| Command | Behaviour | Test |
|---------|-----------|------|
| `pkexec immurok-pam-helper add\|remove <service…>` | Helper beside the binary, else `which`; exit 126 → `Authorization cancelled`; 127 → `No authentication agent` notice; missing helper → `Helper not found`; spawn error → `Could not run pkexec: <e>`; `ERROR:` lines → toasts, else `PAM helper failed` | live: `tests/live_pam.rs::live_pam_remove_and_install`; `src/ops.rs::helper_failed_toasts_every_error_line_and_messages_the_first`, `helper_failed_without_error_lines_falls_back`, `dialog_errors_message_the_dialog_body`, `spawn_and_cancel_toast_the_message` |
| PAM toast wording | `Installed for`, `Removed from`, `Already present for`, `Not present for` | live: same |
| Bluetooth settings | First on `PATH`: `gnome-control-center bluetooth`, `systemsettings kcm_bluetooth`, `systemsettings5 kcm_bluetooth`, `blueman-manager`; order by desktop; else `No Bluetooth settings app found` | `src/logic.rs::bluetooth_settings_prefers_the_running_desktop` (order only) |

## Clipboard

| Rule | Test |
|------|------|
| Quick-fill copies, closes, notifies `Copied to clipboard, cleared in 30 s` | none |
| After 30 s: clear only if the clipboard still holds that value; close the notification | none |
| Auto-exit waits for the 30 s clear | none |
| `quit` (`Ctrl+Q`, menu, D-Bus) in service mode or during a firmware update only closes windows: the process stays and the clear still runs | none |
| `quit` in non-service mode, or `retire`, without a firmware update: exit at once; the clear does not run | none |
| `retire` during a firmware update is ignored: the clear still runs | none |
| Keys page copies (SSH line, OTP code) are never cleared | none |

## Timers and polling

| Timer | Value | Test |
|-------|-------|------|
| Main window `poll` | 2 s while visible, at once on show; no overlap | none |
| Wizard `wizard_probe` | 1 s while visible; no overlap | none |
| Link `pair_progress` | 300 ms; closes 600 ms after success | none |
| Gate hold / ring | 300 ms or 1500 ms / 30 s | none |
| Quick-fill error / clear / countdown | 1.5 s / 30 s / 30 s | none |
| Keys code clear / reload | 30 s / 500 ms | none |
| Toast | 3 s default; 2, 5, 8, 30 s by caller | none |
| Auth countdown | 250 ms | none |
| Exit delay | 400 ms | none |
| Theme debounce | 80 ms | none |
| Enroll poll / idle bitmap check / limit | 150 ms / 3 s / 360 s (client crate) | none |
| Firmware version wait, manifest, download | 1 s poll / 10 s / 60 s (client crate) | none |
| Illustration animation | 33 ms | none |
| Gate timeout covers the device gate | ≥30 s | `src/logic.rs::gate_timeout_constant_covers_device_gate` |

## Keyboard shortcuts

| Key | Where | Test |
|-----|-------|------|
| `Ctrl+Q` | Main window, wizard → `quit` | none |
| Up, Down, Enter, Escape | Quick-fill search, while listing only | none |
| Escape | Confirm and notice modal | none |
| Enter, Escape | Fingerprint rename | none |
| Enter | Key-add fields → submit | none |
| Tab focus ring | Buttons, toggles, nav items | none |

## Logic only in QML

A port must move this logic to code. All rows: test none, unless noted.

| File | Logic | Test |
|------|-------|------|
| `DevicePage.qml` | Host view from `poll`: connecting, daemon down, disconnected, no slots, unsupported, ownership unknown, two cards with per-card action and hint; view frozen while busy; unlink asks again if the warning changed | `tests/unlink.rs::unlink_dialog_warns_unless_another_host_is_linked` (prompt only) |
| `FirmwareGroup.qml` | States `idle`, `checking`, `uptodate`, `ready`, `updating`, `success`, `failed`; check on page entry from idle, success, failed; outdated warning; `hop n/m:` prefix | none |
| `SidebarStatus.qml` | Bluetooth and link text, tone, battery clamp 100 | none |
| `FeaturesPage.qml` | Toggle texts; page disabled while daemon down | none |
| `KeysPage.qml` | Reload on connect change; hide code on page exit or window hide; one `key_get` at a time; full-keystore disable; defaults OTP 128, API 50, SSH 32 | none |
| `KeyAddModal.qml` | `Name cannot be empty.`; byte limits name SSH 15, OTP 29, API 31, service 29; `otpauth://` fills fields; `file://` URL decode; import confirm and progress; partial import text; base32 error shown without prefix | none |
| `FingerprintsPage.qml` | Views; silent `NOT_CONNECTED`; switch card rules; add disabled without free slot | none |
| `EnrollModal.qml` | Six-capture default, subtexts, stream end without result → cancelled | none |
| `GateModal.qml` | Cancel sends `cancel_gate` only if unsettled; late reply ignored | none |
| `LinkGuideModal.qml` | Step states from progress, footers, fallback to raw error | none |
| `LogsPage.qml` | Keeps 1001 lines; pause on scroll up with new-line count; reconnect; stream dropped when window hides; level colours | none |
| `PamPage.qml` | Load once per run; isolation texts; lock screen active if PAM line or touch unlock | none |
| `SetupWizard.qml` | Auto-advance when step complete; pause on manual navigation; bitmap cached while connected; busy locks; `No free fingerprint slot` | none |
| `QuickFill.qml` | Case-insensitive filter on name and service; subtitles; selection clamp; close on focus loss while listing; `cancel_gate` on close while waiting; a `key_get` reply after close is dropped, so nothing reaches the clipboard | none |
| `AuthDialog.qml` | Heading and text per mode; command flattening; whole-second countdown | none |
| `Util.qml` | UTF-8 length and truncation, `123 456` code format, one-line clip, HTML escape | none |
| `ToastHost.qml`, `Theme.qml`, `Main.qml` | Toast stack; derived colours; lifecycle rules above | none |
| `Txt.qml`, `AuthDialog.qml`, `ToastHost.qml`, `LogsPage.qml` | Plain text only, so agent commands, names and log lines cannot add markup; only the connection popup is rich text, with escaping | none |
| Accessibility | Names and roles on buttons, toggles, nav, chips, hints, status lines, toasts, command, countdown | none |

## Rust-side rules behind the UI

| Rule | Test |
|------|------|
| Unlink warning texts and danger flag | `src/logic.rs::unlink_is_harmless_only_when_both_slots_are_linked`, `unlink_of_last_host_warns_about_factory_reset`, `unlink_with_unknown_slots_warns_about_factory_reset`, `offline_unlink_says_the_device_keeps_its_link_and_warns` |
| Unlink result texts | `src/logic.rs::unlink_result_tells_partial_outcomes_apart`, `unlink_result_keeps_errors_and_unknown_replies` |
| Pair failure texts | `src/logic.rs::timeout_text_depends_on_branch`, `ecdh_abort_is_explained`, `needs_reset_is_explained`, `adequate_params_are_ruled_out_as_cause`, `unreadable_params_leave_only_the_failure`, `unknown_errors_pass_through_friendly` |
| Firmware error texts | `src/errors.rs::firmware_errors` |
| Firmware progress merge | `src/logic.rs::stage_events_never_regress_within_a_hop`, `retry_resets_and_reconnect_fills`, `two_hops_merge_and_display_one_based` |
| Plan label, outdated check | `src/logic.rs::plan_text`, `old_signing_era_detection` |
| Wizard completion | `src/logic.rs::unknown_fingerprint_list_counts_as_none_yet`, `everything_done_opens_on_summary`, `device_unpaired_is_not_linked` |
| Lock-screen PAM detection, one include level (include following untested) | `src/logic.rs::stock_login_has_no_immurok_but_follows_auth_includes`, `immurok_auth_line_is_detected`, `commented_or_non_auth_immurok_lines_do_not_count` |
