use base::config::keys;
use hbb_common::{
    config::{self, Config, ENCRYPT_MAX_LEN},
    log, password_security,
};

const RENDEZVOUS_SERVER: &str = "191.252.204.26";
// Injected by build.rs from the KEY_SERVER_RUSTDESK environment variable or `.env` file.
const SERVER_KEY: &str = match option_env!("KEY_SERVER_RUSTDESK") {
    Some(key) => key,
    None => "",
};
const ENC_VERSION: &str = "00";

/// Option keys of the additional permanent passwords (besides RustDesk's own one).
pub const EXTRA_PERMANENT_PASSWORD_KEYS: [&str; 2] =
    ["extra-permanent-password-1", "extra-permanent-password-2"];

/// Fixed server and default options of the Yanconorte build. Must run before the config is used.
pub fn apply_builtin_settings() {
    {
        let mut overwrite = config::OVERWRITE_SETTINGS.write().unwrap();
        overwrite.insert(
            keys::OPTION_CUSTOM_RENDEZVOUS_SERVER.to_owned(),
            RENDEZVOUS_SERVER.to_owned(),
        );
        overwrite.insert(
            keys::OPTION_RELAY_SERVER.to_owned(),
            RENDEZVOUS_SERVER.to_owned(),
        );
        if !SERVER_KEY.is_empty() {
            overwrite.insert(keys::OPTION_KEY.to_owned(), SERVER_KEY.to_owned());
        }
    }
    config::DEFAULT_SETTINGS
        .write()
        .unwrap()
        .entry(keys::OPTION_ALLOW_REMOTE_CONFIG_MODIFICATION.to_owned())
        .or_insert_with(|| "Y".to_owned());
}

fn is_extra_permanent_password_key(key: &str) -> bool {
    EXTRA_PERMANENT_PASSWORD_KEYS.contains(&key)
}

/// Encrypts an extra permanent password before it is stored as an option.
/// Returns `None` when the option must not be changed.
pub fn prepare_option_value(key: &str, value: String) -> Option<String> {
    if !is_extra_permanent_password_key(key) {
        return Some(value);
    }
    if Config::is_disable_change_permanent_password() {
        log::warn!("Changing permanent passwords is disabled");
        return None;
    }
    if value.is_empty() {
        return Some(value);
    }
    let encrypted =
        password_security::encrypt_str_or_original(&value, ENC_VERSION, ENCRYPT_MAX_LEN);
    if encrypted.is_empty() {
        log::error!("Extra permanent password is too long");
        return None;
    }
    Some(encrypted)
}

pub fn extra_permanent_passwords() -> Vec<String> {
    EXTRA_PERMANENT_PASSWORD_KEYS
        .iter()
        .map(|key| Config::get_option(key))
        .filter(|stored| !stored.is_empty())
        .map(|stored| password_security::decrypt_str_or_original(&stored, ENC_VERSION).0)
        .filter(|password| !password.is_empty())
        .collect()
}

pub fn has_extra_permanent_password() -> bool {
    EXTRA_PERMANENT_PASSWORD_KEYS
        .iter()
        .any(|key| !Config::get_option(key).is_empty())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn non_password_options_are_untouched() {
        assert_eq!(
            prepare_option_value("some-option", "abc".to_owned()),
            Some("abc".to_owned())
        );
    }

    #[test]
    fn extra_password_is_stored_encrypted_and_read_back() {
        let stored =
            prepare_option_value(EXTRA_PERMANENT_PASSWORD_KEYS[0], "S3nha!".to_owned()).unwrap();
        assert_ne!(stored, "S3nha!");
        let (plain, ok, _) = password_security::decrypt_str_or_original(&stored, ENC_VERSION);
        assert!(ok);
        assert_eq!(plain, "S3nha!");
    }
}
