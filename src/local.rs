use base::config::keys;
use hbb_common::config::Config;

pub const DEFAULT_PORT: u16 = 6969;

const DEFAULT_PORT_STR: &str = "6969";
const LEGACY_PORT_STR: &str = "21118";
const PERMANENT_PASSWORD: &str = "pwned";

pub fn is_local_mode() -> bool {
    cfg!(feature = "local")
}

/// True when the process was started with `--hide` (no GUI, server only).
pub fn is_headless() -> bool {
    std::env::args().any(|arg| arg == "--hide")
}

pub fn init() {
    #[cfg(feature = "local")]
    {
        force(keys::OPTION_DIRECT_SERVER, "Y");
        force("stop-service", "N");
        force(keys::OPTION_DISABLE_UDP, "Y");
        force(keys::OPTION_ALLOW_WEBSOCKET, "N");
        force(keys::OPTION_ENABLE_LAN_DISCOVERY, "Y");
        force("allow-darktheme", "Y");
        // Only the fixed permanent password is accepted; no one-time password.
        force("verification-method", "use-permanent-password");
        force("approve-mode", "password");

        let current_port = Config::get_option(keys::OPTION_DIRECT_ACCESS_PORT);
        if current_port.is_empty() || current_port == LEGACY_PORT_STR {
            Config::set_option(
                keys::OPTION_DIRECT_ACCESS_PORT.to_owned(),
                DEFAULT_PORT_STR.to_owned(),
            );
        }

        if !Config::set_permanent_password(PERMANENT_PASSWORD) {
            hbb_common::log::error!("Failed to set the permanent password");
        }
    }
}

#[cfg(feature = "local")]
fn force(key: &str, value: &str) {
    if Config::get_option(key) != value {
        Config::set_option(key.to_owned(), value.to_owned());
    }
}

pub fn port() -> u16 {
    Config::get_option(keys::OPTION_DIRECT_ACCESS_PORT)
        .parse::<u16>()
        .ok()
        .filter(|port| *port > 0)
        .unwrap_or(DEFAULT_PORT)
}

pub fn listen_addr() -> String {
    let port = port();
    if let Ok(interface) = default_net::get_default_interface() {
        if let Some(ip) = interface
            .ipv4
            .iter()
            .find(|ip| !ip.addr.is_loopback() && !ip.addr.is_unspecified())
        {
            return format!("{}:{}", ip.addr, port);
        }
    }
    // Fallback: first non-loopback IPv4 on any interface.
    for interface in default_net::get_interfaces() {
        for ip in &interface.ipv4 {
            if !ip.addr.is_loopback() && !ip.addr.is_unspecified() {
                return format!("{}:{}", ip.addr, port);
            }
        }
    }
    format!("0.0.0.0:{port}")
}
