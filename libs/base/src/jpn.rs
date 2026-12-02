use crate::config::keys;
use hbb_common::{config, log};
use serde_derive::{Deserialize, Serialize};
use std::{collections::HashMap, path::{Path, PathBuf}};

pub const JPN_CONFIG_FILENAME: &str = "rustdesk-jpn.json";

#[derive(Debug, Default, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct JpnEditionConfig {
    #[serde(default)]
    pub app_name: String,
    #[serde(default)]
    pub id_server: String,
    #[serde(default)]
    pub relay_server: String,
    #[serde(default)]
    pub api_server: String,
    #[serde(default)]
    pub key: String,
    #[serde(default)]
    pub lock_server: bool,
    #[serde(default)]
    pub use_websocket: bool,
    #[serde(default)]
    pub classic_ui: bool,
}

impl JpnEditionConfig {
    pub fn from_compile_env() -> Self {
        Self {
            app_name: option_env!("RUSTDESK_JPN_APP_NAME")
                .unwrap_or_default()
                .trim()
                .to_owned(),
            id_server: option_env!("RUSTDESK_JPN_ID_SERVER")
                .unwrap_or_default()
                .trim()
                .to_owned(),
            relay_server: option_env!("RUSTDESK_JPN_RELAY_SERVER")
                .unwrap_or_default()
                .trim()
                .to_owned(),
            api_server: option_env!("RUSTDESK_JPN_API_SERVER")
                .unwrap_or_default()
                .trim()
                .to_owned(),
            key: option_env!("RUSTDESK_JPN_KEY")
                .unwrap_or_default()
                .trim()
                .to_owned(),
            lock_server: matches!(
                option_env!("RUSTDESK_JPN_LOCK_SERVER"),
                Some("1" | "true" | "Y" | "y")
            ),
            use_websocket: matches!(
                option_env!("RUSTDESK_JPN_USE_WEBSOCKET"),
                Some("1" | "true" | "Y" | "y")
            ),
            classic_ui: false,
        }
    }

    pub fn merge_over(&mut self, other: Self) {
        if !other.app_name.trim().is_empty() {
            self.app_name = other.app_name.trim().to_owned();
        }
        if !other.id_server.trim().is_empty() {
            self.id_server = other.id_server.trim().to_owned();
        }
        if !other.relay_server.trim().is_empty() {
            self.relay_server = other.relay_server.trim().to_owned();
        }
        if !other.api_server.trim().is_empty() {
            self.api_server = other.api_server.trim().to_owned();
        }
        if !other.key.trim().is_empty() {
            self.key = other.key.trim().to_owned();
        }
        if other.lock_server {
            self.lock_server = true;
        }
        if other.use_websocket {
            self.use_websocket = true;
        }
        if other.classic_ui {
            self.classic_ui = true;
        }
    }

    pub fn parse_json_str(raw: &str) -> Result<Self, serde_json::Error> {
        serde_json::from_str::<Self>(raw.trim_start_matches('\u{FEFF}'))
    }

    pub fn apply_env_map(&mut self, env_lookup: impl Fn(&str) -> Option<String>) {
        let mut overlay = Self::default();
        if let Some(v) = env_lookup("RUSTDESK_JPN_APP_NAME") {
            overlay.app_name = v;
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_ID_SERVER") {
            overlay.id_server = v;
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_RELAY_SERVER") {
            overlay.relay_server = v;
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_API_SERVER") {
            overlay.api_server = v;
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_KEY") {
            overlay.key = v;
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_LOCK_SERVER") {
            overlay.lock_server = matches!(v.trim(), "1" | "true" | "TRUE" | "Y" | "y");
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_USE_WEBSOCKET") {
            overlay.use_websocket = matches!(v.trim(), "1" | "true" | "TRUE" | "Y" | "y");
        }
        if let Some(v) = env_lookup("RUSTDESK_JPN_CLASSIC_UI") {
            overlay.classic_ui = matches!(v.trim(), "1" | "true" | "TRUE" | "Y" | "y");
        }
        self.merge_over(overlay);
    }

    pub fn has_server_config(&self) -> bool {
        !self.id_server.is_empty()
            || !self.relay_server.is_empty()
            || !self.api_server.is_empty()
            || !self.key.is_empty()
    }
}

pub fn candidate_config_paths() -> Vec<PathBuf> {
    let mut paths = Vec::new();
    #[cfg(debug_assertions)]
    paths.push(PathBuf::from(JPN_CONFIG_FILENAME));
    if let Ok(exe) = std::env::current_exe() {
        if let Some(parent) = exe.parent() {
            paths.push(parent.join(JPN_CONFIG_FILENAME));
        }
    }
    if let Ok(appdata) = std::env::var("APPDATA") {
        if !appdata.is_empty() {
            paths.push(
                Path::new(&appdata)
                    .join("RustDesk")
                    .join("config")
                    .join(JPN_CONFIG_FILENAME),
            );
        }
    }
    if let Ok(programdata) = std::env::var("ProgramData") {
        if !programdata.is_empty() {
            paths.push(
                Path::new(&programdata)
                    .join("RustDesk")
                    .join("config")
                    .join(JPN_CONFIG_FILENAME),
            );
        }
    }
    paths
}

const MAX_JPN_CONFIG_BYTES: u64 = 64 * 1024;

pub fn load_resolved_config() -> JpnEditionConfig {
    let mut cfg = JpnEditionConfig::from_compile_env();
    for path in candidate_config_paths() {
        if !path.is_file() {
            continue;
        }
        if let Ok(meta) = std::fs::metadata(&path) {
            if meta.len() > MAX_JPN_CONFIG_BYTES {
                log::warn!(
                    "Skipping oversized {} ({} bytes > {} limit)",
                    path.display(),
                    meta.len(),
                    MAX_JPN_CONFIG_BYTES
                );
                continue;
            }
        }
        match std::fs::read_to_string(&path) {
            Ok(raw) => match JpnEditionConfig::parse_json_str(&raw) {
                Ok(file_cfg) => {
                    cfg.merge_over(file_cfg);
                    break;
                }
                Err(err) => {
                    log::warn!("Invalid {}: {}", path.display(), err);
                }
            },
            Err(err) => {
                log::warn!("Failed to read {}: {}", path.display(), err);
            }
        }
    }
    cfg.apply_env_map(|k| std::env::var(k).ok());
    cfg
}

pub fn build_default_local_settings() -> HashMap<String, String> {
    let mut m = HashMap::new();
    m.insert(keys::OPTION_LANGUAGE.to_owned(), "ja".to_owned());
    m
}

pub fn build_default_display_settings() -> HashMap<String, String> {
    let mut m = HashMap::new();
    m.insert(keys::OPTION_KEYBOARD_MODE.to_owned(), "map".to_owned());
    m.insert(keys::OPTION_VIEW_STYLE.to_owned(), "adaptive".to_owned());
    m.insert(keys::OPTION_SHOW_QUALITY_MONITOR.to_owned(), "N".to_owned());
    m
}

pub fn build_default_server_settings(cfg: &JpnEditionConfig) -> HashMap<String, String> {
    let mut m = HashMap::new();
    // Prioritize IPv6 direct P2P for Japanese IPoE (MAP-E / DS-Lite) fiber networks.
    m.insert(keys::OPTION_ENABLE_IPV6_PUNCH.to_owned(), "Y".to_owned());
    m.insert(keys::OPTION_ENABLE_UDP_PUNCH.to_owned(), "Y".to_owned());
    m.insert(keys::OPTION_ENABLE_WEBRTC.to_owned(), "Y".to_owned());
    m.insert(keys::OPTION_ENABLE_HWCODEC.to_owned(), "Y".to_owned());
    // Disable heavy enterprise features by default for lightweight operation.
    m.insert(keys::OPTION_ENABLE_TUNNEL.to_owned(), "N".to_owned());
    m.insert(keys::OPTION_ENABLE_REMOTE_PRINTER.to_owned(), "N".to_owned());
    m.insert(keys::OPTION_ENABLE_TERMINAL.to_owned(), "N".to_owned());
    m.insert(keys::OPTION_ENABLE_CAMERA.to_owned(), "N".to_owned());

    if !cfg.id_server.is_empty() {
        m.insert(
            keys::OPTION_CUSTOM_RENDEZVOUS_SERVER.to_owned(),
            cfg.id_server.clone(),
        );
    }
    if !cfg.relay_server.is_empty() {
        m.insert(
            keys::OPTION_RELAY_SERVER.to_owned(),
            cfg.relay_server.clone(),
        );
    }
    if !cfg.api_server.is_empty() {
        m.insert(keys::OPTION_API_SERVER.to_owned(), cfg.api_server.clone());
    }
    if !cfg.key.is_empty() {
        m.insert(keys::OPTION_KEY.to_owned(), cfg.key.clone());
    }
    if cfg.use_websocket {
        m.insert(keys::OPTION_ALLOW_WEBSOCKET.to_owned(), "Y".to_owned());
    }
    m
}

pub fn build_builtin_declutter_settings(cfg: &JpnEditionConfig) -> HashMap<String, String> {
    let mut m = HashMap::new();
    m.insert(
        keys::OPTION_HIDE_TOOLBAR_TCP_TUNNELING.to_owned(),
        "Y".to_owned(),
    );
    m.insert(keys::OPTION_HIDE_TOOLBAR_TERMINAL.to_owned(), "Y".to_owned());
    m.insert(
        keys::OPTION_HIDE_TOOLBAR_VIEW_CAMERA.to_owned(),
        "Y".to_owned(),
    );
    m.insert(
        keys::OPTION_HIDE_REMOTE_PRINTER_SETTINGS.to_owned(),
        "Y".to_owned(),
    );
    if !cfg.use_websocket || cfg.lock_server {
        m.insert(
            keys::OPTION_HIDE_WEBSOCKET_SETTINGS.to_owned(),
            "Y".to_owned(),
        );
    }
    // Unify account sign-in around OIDC (Google Account Login) and hide legacy password login forms.
    m.insert(
        keys::OPTION_HIDE_ACCOUNT_PASSWORD_LOGIN.to_owned(),
        "Y".to_owned(),
    );
    if cfg.classic_ui {
        m.insert(keys::OPTION_JPN_CLASSIC_UI.to_owned(), "Y".to_owned());
    }
    if cfg.lock_server && cfg.has_server_config() {
        m.insert(keys::OPTION_HIDE_SERVER_SETTINGS.to_owned(), "Y".to_owned());
    }
    m
}

pub fn apply_startup_defaults() {
    let cfg = load_resolved_config();
    if !cfg.app_name.is_empty() {
        *config::APP_NAME.write().unwrap() = cfg.app_name.clone();
    }

    {
        let mut local = config::DEFAULT_LOCAL_SETTINGS.write().unwrap();
        for (k, v) in build_default_local_settings() {
            local.entry(k).or_insert(v);
        }
    }
    {
        let mut display = config::DEFAULT_DISPLAY_SETTINGS.write().unwrap();
        for (k, v) in build_default_display_settings() {
            display.entry(k).or_insert(v);
        }
    }
    {
        let server_defaults = build_default_server_settings(&cfg);
        if cfg.lock_server && cfg.has_server_config() {
            let mut overwrite = config::OVERWRITE_SETTINGS.write().unwrap();
            for (k, v) in &server_defaults {
                if matches!(
                    k.as_str(),
                    keys::OPTION_CUSTOM_RENDEZVOUS_SERVER
                        | keys::OPTION_RELAY_SERVER
                        | keys::OPTION_API_SERVER
                        | keys::OPTION_KEY
                        | keys::OPTION_ALLOW_WEBSOCKET
                ) {
                    overwrite.insert(k.clone(), v.clone());
                }
            }
        }
        let mut settings = config::DEFAULT_SETTINGS.write().unwrap();
        for (k, v) in server_defaults {
            settings.entry(k).or_insert(v);
        }
    }
    {
        let mut builtin = config::BUILTIN_SETTINGS.write().unwrap();
        for (k, v) in build_builtin_declutter_settings(&cfg) {
            builtin.entry(k).or_insert(v);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_jpn_json_and_applies_env_overrides() {
        let json = "\u{FEFF}{\n            \"id_server\": \"hbbs.tokyo.example.jp:21116\",\n            \"relay_server\": \"hbbr.tokyo.example.jp:21117\",\n            \"api_server\": \"https://api.tokyo.example.jp\",\n            \"key\": \"pubkey_tokyo_123=\"\n        }";
        let mut cfg = JpnEditionConfig::parse_json_str(json).unwrap();
        assert_eq!(cfg.id_server, "hbbs.tokyo.example.jp:21116");
        assert!(!cfg.lock_server);

        cfg.apply_env_map(|k| match k {
            "RUSTDESK_JPN_RELAY_SERVER" => Some("hbbr.osaka.example.jp:21117".to_owned()),
            "RUSTDESK_JPN_LOCK_SERVER" => Some("true".to_owned()),
            _ => None,
        });
        assert_eq!(cfg.id_server, "hbbs.tokyo.example.jp:21116");
        assert_eq!(cfg.relay_server, "hbbr.osaka.example.jp:21117");
        assert!(cfg.lock_server);
    }

    #[test]
    fn generates_japanese_lightweight_and_ipv6_presets() {
        let cfg = JpnEditionConfig {
            id_server: "hbbs.jp".to_owned(),
            api_server: "https://api.jp".to_owned(),
            lock_server: true,
            use_websocket: true,
            ..Default::default()
        };
        let local = build_default_local_settings();
        assert_eq!(local.get(keys::OPTION_LANGUAGE).map(String::as_str), Some("ja"));

        let display = build_default_display_settings();
        assert_eq!(
            display.get(keys::OPTION_KEYBOARD_MODE).map(String::as_str),
            Some("map")
        );

        let server = build_default_server_settings(&cfg);
        assert_eq!(
            server.get(keys::OPTION_ALLOW_WEBSOCKET).map(String::as_str),
            Some("Y")
        );
        assert_eq!(
            server.get(keys::OPTION_ENABLE_IPV6_PUNCH).map(String::as_str),
            Some("Y")
        );
        assert_eq!(
            server.get(keys::OPTION_ENABLE_TUNNEL).map(String::as_str),
            Some("N")
        );
        assert_eq!(
            server.get(keys::OPTION_ENABLE_REMOTE_PRINTER).map(String::as_str),
            Some("N")
        );
        assert_eq!(
            server
                .get(keys::OPTION_CUSTOM_RENDEZVOUS_SERVER)
                .map(String::as_str),
            Some("hbbs.jp")
        );

        let builtin = build_builtin_declutter_settings(&cfg);
        assert_eq!(
            builtin.get(keys::OPTION_HIDE_SERVER_SETTINGS).map(String::as_str),
            Some("Y")
        );
        assert_eq!(
            builtin
                .get(keys::OPTION_HIDE_TOOLBAR_TCP_TUNNELING)
                .map(String::as_str),
            Some("Y")
        );
        assert_eq!(
            builtin
                .get(keys::OPTION_HIDE_ACCOUNT_PASSWORD_LOGIN)
                .map(String::as_str),
            Some("Y")
        );
    }
}
