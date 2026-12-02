//! Japanese JIS 106/109 keyboard normalization and local Windows IME guard.

pub const VK_KANA: u32 = 0x15;
pub const VK_KANJI: u32 = 0x19;
pub const VK_CONVERT: u32 = 0x1C;
pub const VK_NONCONVERT: u32 = 0x1D;
pub const VK_OEM_5: u32 = 0xDC;
pub const VK_OEM_102: u32 = 0xE2;
pub const VK_PROCESSKEY: u32 = 0xE5;
pub const VK_OEM_ATTN: u32 = 0xF0;
pub const VK_OEM_COPY: u32 = 0xF2;
pub const VK_OEM_AUTO: u32 = 0xF3;
pub const VK_OEM_ENLW: u32 = 0xF4;

pub const SC_JIS_HANKAKU_ZENKAKU: u32 = 0x29;
pub const SC_JIS_CAPSLOCK_EISU: u32 = 0x3A;
pub const SC_JIS_KATAKANA_HIRAGANA: u32 = 0x70;
pub const SC_JIS_BACKSLASH_RO: u32 = 0x73;
pub const SC_JIS_HENKAN: u32 = 0x79;
pub const SC_JIS_MUHENKAN: u32 = 0x7B;
pub const SC_JIS_YEN_PIPE: u32 = 0x7D;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum JisSpecialAction {
    /// Emit both key-down and key-up on press so Windows OEM toggle keys
    /// (`VK_OEM_AUTO` / `VK_OEM_ENLW` / `VK_OEM_COPY`) never get stuck or require double taps.
    TapScancode(u32),
    /// Ignore orphan release events for OEM auto-toggle keys already tapped on press.
    SuppressOrphanRelease,
    /// Forward a normalized JIS hardware scancode with the original down/up state.
    ForwardScancode { scancode: u32, down: bool },
}

/// Resolves Windows JIS 106/109 special keys and `VK_PROCESSKEY` into deterministic scancode actions.
/// Returns `None` for ordinary keys that should follow the standard keyboard path.
pub fn classify_win_jis_key(
    position_code: u32,
    platform_vk: u32,
    down: bool,
) -> Option<JisSpecialAction> {
    match platform_vk {
        // Windows JIS `半角/全角` alternates between 0xF3 and 0xF4 without normal press/release pairing.
        VK_OEM_AUTO | VK_OEM_ENLW => {
            if down {
                Some(JisSpecialAction::TapScancode(SC_JIS_HANKAKU_ZENKAKU))
            } else {
                Some(JisSpecialAction::SuppressOrphanRelease)
            }
        }
        VK_KANJI => {
            let sc = if position_code == 0 {
                SC_JIS_HANKAKU_ZENKAKU
            } else {
                position_code
            };
            Some(JisSpecialAction::ForwardScancode { scancode: sc, down })
        }
        VK_OEM_COPY => {
            if down {
                Some(JisSpecialAction::TapScancode(SC_JIS_KATAKANA_HIRAGANA))
            } else {
                Some(JisSpecialAction::SuppressOrphanRelease)
            }
        }
        VK_KANA if position_code == 0 || position_code == SC_JIS_KATAKANA_HIRAGANA => {
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_KATAKANA_HIRAGANA,
                down,
            })
        }
        VK_CONVERT if position_code == 0 || position_code == SC_JIS_HENKAN => {
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_HENKAN,
                down,
            })
        }
        VK_NONCONVERT if position_code == 0 || position_code == SC_JIS_MUHENKAN => {
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_MUHENKAN,
                down,
            })
        }
        VK_OEM_ATTN if position_code == 0 || position_code == SC_JIS_CAPSLOCK_EISU => {
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_CAPSLOCK_EISU,
                down,
            })
        }
        // JIS `ろ` (\ / _) key: ensure synthetic/0-scancode events map to JIS 0x73 rather than ISO 0x56.
        VK_OEM_102 if position_code == 0 || position_code == SC_JIS_BACKSLASH_RO => {
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_BACKSLASH_RO,
                down,
            })
        }
        // JIS `¥` (|) key next to Backspace.
        VK_OEM_5 if position_code == SC_JIS_YEN_PIPE => Some(JisSpecialAction::ForwardScancode {
            scancode: SC_JIS_YEN_PIPE,
            down,
        }),
        // If local IME intercepted a key as `VK_PROCESSKEY`, preserve its physical hardware scancode.
        VK_PROCESSKEY if position_code > 0 && (position_code <= 0xFF || (position_code >> 8) == 0xE0) => {
            Some(JisSpecialAction::ForwardScancode {
                scancode: position_code,
                down,
            })
        }
        _ => None,
    }
}

#[cfg(target_os = "windows")]
mod win_ime {
    use crate::config::keys;
    use hbb_common::config::LocalConfig;
    use std::{
        ffi::c_void,
        ptr::null_mut,
        sync::atomic::{AtomicUsize, Ordering},
    };
    use winapi::{
        shared::{
            minwindef::{BOOL, DWORD},
            windef::HWND,
        },
        um::winuser::{GetForegroundWindow, GetWindowThreadProcessId},
    };

    const IACE_DEFAULT: DWORD = 0x0010;

    #[link(name = "imm32")]
    extern "system" {
        fn ImmAssociateContextEx(hwnd: HWND, himc: *mut c_void, dw_flags: DWORD) -> BOOL;
    }

    static SUSPENDED_HWND: AtomicUsize = AtomicUsize::new(0);

    pub fn set_local_ime_suspended(suspend: bool) {
        if suspend {
            if LocalConfig::get_option(keys::OPTION_JPN_AUTO_DISABLE_LOCAL_IME) == "N" {
                return;
            }
            let hwnd = unsafe { GetForegroundWindow() };
            if hwnd.is_null() {
                return;
            }
            let mut pid: DWORD = 0;
            unsafe {
                GetWindowThreadProcessId(hwnd, &mut pid);
            }
            if pid != std::process::id() {
                return;
            }
            let prev = SUSPENDED_HWND.swap(hwnd as usize, Ordering::SeqCst);
            if prev != 0 && prev != hwnd as usize {
                unsafe {
                    let _ = ImmAssociateContextEx(prev as HWND, null_mut(), IACE_DEFAULT);
                }
            }
            unsafe {
                let _ = ImmAssociateContextEx(hwnd, null_mut(), 0);
            }
        } else {
            let prev = SUSPENDED_HWND.swap(0, Ordering::SeqCst);
            if prev != 0 {
                unsafe {
                    let _ = ImmAssociateContextEx(prev as HWND, null_mut(), IACE_DEFAULT);
                }
            }
        }
    }
}

#[cfg(target_os = "windows")]
pub use win_ime::set_local_ime_suspended;

#[cfg(not(target_os = "windows"))]
pub fn set_local_ime_suspended(_suspend: bool) {}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hankaku_zenkaku_auto_toggle_emits_clean_tap_and_drops_orphan_release() {
        assert_eq!(
            classify_win_jis_key(SC_JIS_HANKAKU_ZENKAKU, VK_OEM_AUTO, true),
            Some(JisSpecialAction::TapScancode(SC_JIS_HANKAKU_ZENKAKU))
        );
        assert_eq!(
            classify_win_jis_key(SC_JIS_HANKAKU_ZENKAKU, VK_OEM_ENLW, true),
            Some(JisSpecialAction::TapScancode(SC_JIS_HANKAKU_ZENKAKU))
        );
        assert_eq!(
            classify_win_jis_key(SC_JIS_HANKAKU_ZENKAKU, VK_OEM_AUTO, false),
            Some(JisSpecialAction::SuppressOrphanRelease)
        );
    }

    #[test]
    fn henkan_muhenkan_and_jis_backslash_yen_preserve_jis_scancodes() {
        assert_eq!(
            classify_win_jis_key(0, VK_CONVERT, true),
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_HENKAN,
                down: true
            })
        );
        assert_eq!(
            classify_win_jis_key(0, VK_NONCONVERT, false),
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_MUHENKAN,
                down: false
            })
        );
        assert_eq!(
            classify_win_jis_key(SC_JIS_BACKSLASH_RO, VK_OEM_102, true),
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_BACKSLASH_RO,
                down: true
            })
        );
        assert_eq!(
            classify_win_jis_key(SC_JIS_YEN_PIPE, VK_OEM_5, true),
            Some(JisSpecialAction::ForwardScancode {
                scancode: SC_JIS_YEN_PIPE,
                down: true
            })
        );
    }

    #[test]
    fn ime_processkey_recovers_underlying_hardware_scancode() {
        assert_eq!(
            classify_win_jis_key(0x1E, VK_PROCESSKEY, true),
            Some(JisSpecialAction::ForwardScancode {
                scancode: 0x1E,
                down: true
            })
        );
        // Ordinary ASCII key without IME interception stays on standard path.
        assert_eq!(classify_win_jis_key(0x1E, 0x41, true), None);
    }
}
