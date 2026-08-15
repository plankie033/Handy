//! Publishes the recording state to a JSON file so a waybar module can render it.
//!
//! Linux only. Every failure is swallowed — this must never affect the app.

use crate::tray::TrayIconState;
use std::sync::Mutex;

static LAST_TEXT: Mutex<String> = Mutex::new(String::new());

/// Remembers the most recent transcription, used as the idle tooltip.
pub fn set_last_text(text: &str) {
    if let Ok(mut last) = LAST_TEXT.lock() {
        last.clear();
        last.push_str(text);
    }
}

/// Builds the waybar `return-type: json` payload for the given state.
fn payload(state: TrayIconState, last_text: &str) -> String {
    let (text, class, tooltip) = match state {
        TrayIconState::Idle => {
            let tooltip = if last_text.trim().is_empty() {
                "Handy — F9 om te dicteren"
            } else {
                last_text
            };
            ("󰍬", "idle", tooltip)
        }
        TrayIconState::Recording => ("󰍬", "recording", "Opname… F9 om te stoppen"),
        TrayIconState::Transcribing => ("󰗋", "transcribing", "Transcriberen…"),
    };

    let tooltip: String = tooltip.chars().take(200).collect();
    serde_json::json!({ "text": text, "tooltip": tooltip, "class": class }).to_string()
}

/// Writes the state to `$XDG_RUNTIME_DIR/handy/status.json` and signals waybar.
pub fn publish(state: TrayIconState) {
    let last_text = LAST_TEXT.lock().map(|t| t.clone()).unwrap_or_default();
    let json = payload(state, &last_text);

    let dir = std::path::PathBuf::from(
        std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".to_string()),
    )
    .join("handy");
    let tmp = dir.join("status.json.tmp");

    if let Err(e) = std::fs::create_dir_all(&dir)
        .and_then(|()| std::fs::write(&tmp, json))
        .and_then(|()| std::fs::rename(&tmp, dir.join("status.json")))
    {
        log::debug!("status file write failed: {e}");
        return;
    }

    let _ = std::process::Command::new("pkill")
        .args(["-RTMIN+12", "waybar"])
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn payload_escapes_and_truncates() {
        let json = payload(TrayIconState::Idle, "he said \"hi\"\\then\nnewline");
        let value: serde_json::Value = serde_json::from_str(&json).expect("valid json");
        assert_eq!(value["tooltip"], "he said \"hi\"\\then\nnewline");
        assert_eq!(value["class"], "idle");

        // Multi-byte chars: truncation must land on a char boundary.
        let long = "é".repeat(500);
        let json = payload(TrayIconState::Idle, &long);
        let value: serde_json::Value = serde_json::from_str(&json).expect("valid json");
        assert_eq!(value["tooltip"].as_str().unwrap().chars().count(), 200);
    }
}
