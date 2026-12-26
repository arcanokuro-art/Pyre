//! Contratos de intercambio JSON para la primera etapa del puente.
use pyre_domain::{DomainError, Profile};
use pyre_simulation::{advance, Advance, Snapshot};
use serde_json::{json, Value};

fn response(result: Result<Value, DomainError>) -> String {
    let value = match result {
        Ok(data) => json!({"ok": true, "data": data}),
        Err(error) => json!({"ok": false, "error": error}),
    };
    value.to_string()
}

fn invalid_json() -> DomainError {
    DomainError::new(
        "json_invalido",
        "El documento JSON no cumple el contrato esperado.",
    )
}

#[flutter_rust_bridge::frb(sync)]
pub fn core_version() -> String {
    env!("CARGO_PKG_VERSION").into()
}

#[flutter_rust_bridge::frb(sync)]
pub fn validate_profile_json(document: String) -> String {
    response((|| {
        let profile: Profile = serde_json::from_str(&document).map_err(|_| invalid_json())?;
        profile.validate()?;
        serde_json::to_value(profile).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_simulation_json(snapshot: String, proposal: String) -> String {
    response((|| {
        let state: Snapshot = serde_json::from_str(&snapshot).map_err(|_| invalid_json())?;
        let request: Advance = serde_json::from_str(&proposal).map_err(|_| invalid_json())?;
        let next = advance(&state, &request)?;
        serde_json::to_value(next).map_err(|_| invalid_json())
    })())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn invalid_input_is_reported_in_spanish() {
        let result: Value = serde_json::from_str(&validate_profile_json("{".into())).unwrap();
        assert_eq!(result["ok"], false);
        assert_eq!(result["error"]["code"], "json_invalido");
    }
}

/// La ruta debe provenir del directorio privado seleccionado por la aplicación.
/// Las operaciones de disco se exponen de forma asíncrona a Dart.
#[flutter_rust_bridge::frb]
pub fn save_profile_json(path: String, document: String, expected_revision: u64) -> String {
    response((|| {
        let profile: Profile = serde_json::from_str(&document).map_err(|_| invalid_json())?;
        let mut store = pyre_storage::Store::open(std::path::Path::new(&path))?;
        store.save_profile(&profile, expected_revision)?;
        serde_json::to_value(profile).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn load_profile_json(path: String, id: String) -> String {
    response((|| {
        let store = pyre_storage::Store::open(std::path::Path::new(&path))?;
        serde_json::to_value(store.load_profile(&id)?).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn apply_simulation_json(path: String, proposal: String) -> String {
    response((|| {
        let request: Advance = serde_json::from_str(&proposal).map_err(|_| invalid_json())?;
        let mut store = pyre_storage::Store::open(std::path::Path::new(&path))?;
        serde_json::to_value(store.advance(&request)?).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn create_simulation_json(path: String, snapshot: String) -> String {
    response((|| {
        let state: Snapshot = serde_json::from_str(&snapshot).map_err(|_| invalid_json())?;
        let mut store = pyre_storage::Store::open(std::path::Path::new(&path))?;
        store.create_snapshot(&state)?;
        serde_json::to_value(state).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn valid_memory_json(story_id: String, messages: String, checkpoints: String) -> String {
    response((|| {
        let messages: Vec<pyre_memory::Message> =
            serde_json::from_str(&messages).map_err(|_| invalid_json())?;
        let checkpoints: Vec<pyre_memory::Checkpoint> =
            serde_json::from_str(&checkpoints).map_err(|_| invalid_json())?;
        serde_json::to_value(pyre_memory::valid_checkpoints(
            &story_id,
            &messages,
            &checkpoints,
        ))
        .map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn scan_lore_json(document: String) -> String {
    response((|| {
        let input: Value = serde_json::from_str(&document).map_err(|_| invalid_json())?;
        let entries: Vec<pyre_lore::Entry> =
            serde_json::from_value(input.get("entries").cloned().ok_or_else(invalid_json)?)
                .map_err(|_| invalid_json())?;
        let text = input
            .get("text")
            .and_then(Value::as_str)
            .ok_or_else(invalid_json)?;
        let rolls: std::collections::BTreeMap<String, u32> =
            serde_json::from_value(input.get("rolls").cloned().ok_or_else(invalid_json)?)
                .map_err(|_| invalid_json())?;
        if rolls.values().any(|v| *v >= 100) {
            return Err(invalid_json());
        }
        let char_name = input
            .get("char_name")
            .and_then(Value::as_str)
            .unwrap_or("{{char}}");
        let user_name = input
            .get("user_name")
            .and_then(Value::as_str)
            .unwrap_or("{{user}}");
        let hits = pyre_lore::scan(
            &entries,
            text,
            |s| {
                s.replace("{{char}}", char_name)
                    .replace("{{user}}", user_name)
            },
            |id| rolls.get(id).copied().unwrap_or(100),
        );
        serde_json::to_value(hits).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn plan_prompt_json(document: String) -> String {
    response((|| {
        let input: Value = serde_json::from_str(&document).map_err(|_| invalid_json())?;
        let segments: Vec<pyre_prompt::Segment> =
            serde_json::from_value(input.get("segments").cloned().ok_or_else(invalid_json)?)
                .map_err(|_| invalid_json())?;
        let limit = input
            .get("context_limit")
            .and_then(Value::as_u64)
            .and_then(|v| usize::try_from(v).ok())
            .ok_or_else(invalid_json)?;
        let reserved = input
            .get("reserved_output")
            .and_then(Value::as_u64)
            .and_then(|v| usize::try_from(v).ok())
            .ok_or_else(invalid_json)?;
        serde_json::to_value(pyre_prompt::plan(&segments, limit, reserved)?)
            .map_err(|_| invalid_json())
    })())
}

/// Genera una propuesta sin persistirla. La confirmación usa apply_simulation_json.
#[flutter_rust_bridge::frb]
pub fn plan_simulation_json(snapshot: String, request: String) -> String {
    response((|| {
        let state: Snapshot = serde_json::from_str(&snapshot).map_err(|_| invalid_json())?;
        let request: pyre_simulation::PlanningRequest =
            serde_json::from_str(&request).map_err(|_| invalid_json())?;
        serde_json::to_value(pyre_simulation::plan(&state, &request)?).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn start_api_json(id: String, request: String, key: String) -> String {
    response((|| {
        let request: pyre_api::Request =
            serde_json::from_str(&request).map_err(|_| invalid_json())?;
        pyre_api::jobs::start(id, request, key)?;
        Ok(Value::Null)
    })())
}

#[flutter_rust_bridge::frb]
pub fn poll_api_json(id: String, cursor: u64) -> String {
    response((|| {
        let cursor = usize::try_from(cursor).map_err(|_| invalid_json())?;
        serde_json::to_value(pyre_api::jobs::poll(&id, cursor)?).map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn cancel_api_json(id: String) -> String {
    response(pyre_api::jobs::cancel(&id).map(|_| Value::Null))
}

#[flutter_rust_bridge::frb]
pub fn release_api_json(id: String) -> String {
    response(pyre_api::jobs::release(&id).map(|_| Value::Null))
}

/// Prepara una iteración del planificador sin confirmar cambios.
#[flutter_rust_bridge::frb]
pub fn schedule_simulation_json(snapshot: String, request: String) -> String {
    response((|| {
        let state: Snapshot = serde_json::from_str(&snapshot).map_err(|_| invalid_json())?;
        let request: pyre_simulation::ScheduleRequest =
            serde_json::from_str(&request).map_err(|_| invalid_json())?;
        serde_json::to_value(pyre_simulation::schedule(&state, &request)?)
            .map_err(|_| invalid_json())
    })())
}

#[flutter_rust_bridge::frb]
pub fn load_simulation_json(path: String, story_id: String, branch_id: String) -> String {
    response((|| {
        let store = pyre_storage::Store::open(std::path::Path::new(&path))?;
        let scope = pyre_domain::StoryScope {
            story_id,
            branch_id,
        };
        serde_json::to_value(store.load_snapshot(&scope)?).map_err(|_| invalid_json())
    })())
}

fn transfer_limits() -> pyre_transfer::Limits {
    pyre_transfer::Limits {
        archive_bytes: 32 * 1024 * 1024,
        expanded_bytes: 64 * 1024 * 1024,
        files: 256,
    }
}

#[flutter_rust_bridge::frb]
pub fn export_bundle_json(document: String) -> String {
    use base64::{engine::general_purpose::STANDARD, Engine};
    response((|| {
        if document.len() > 90 * 1024 * 1024 {
            return Err(invalid_json());
        }
        let input: Value = serde_json::from_str(&document).map_err(|_| invalid_json())?;
        let profile: Profile =
            serde_json::from_value(input.get("profile").cloned().ok_or_else(invalid_json)?)
                .map_err(|_| invalid_json())?;
        let items = input
            .get("media")
            .and_then(Value::as_array)
            .ok_or_else(invalid_json)?;
        if items.len() > 254 {
            return Err(invalid_json());
        }
        let mut media = Vec::new();
        let mut remaining = transfer_limits().expanded_bytes;
        for item in items {
            let mime = item
                .get("mime")
                .and_then(Value::as_str)
                .ok_or_else(invalid_json)?;
            let data = item
                .get("data")
                .and_then(Value::as_str)
                .ok_or_else(invalid_json)?;
            if data.len() > remaining.saturating_mul(4) / 3 + 4 {
                return Err(invalid_json());
            }
            let bytes = STANDARD.decode(data).map_err(|_| invalid_json())?;
            remaining = remaining
                .checked_sub(bytes.len())
                .ok_or_else(invalid_json)?;
            media.push(pyre_transfer::Media {
                mime: mime.into(),
                bytes,
            });
        }
        let bytes = pyre_transfer::export_bundle(
            &pyre_transfer::Bundle { profile, media },
            transfer_limits(),
        )?;
        Ok(json!({"data": STANDARD.encode(bytes)}))
    })())
}

#[flutter_rust_bridge::frb]
pub fn import_bundle_json(data: String) -> String {
    use base64::{engine::general_purpose::STANDARD, Engine};
    response((|| {
        if data.len() > transfer_limits().archive_bytes * 4 / 3 + 4 {
            return Err(invalid_json());
        }
        let bytes = STANDARD.decode(data).map_err(|_| invalid_json())?;
        let bundle = pyre_transfer::import_bundle(&bytes, transfer_limits())?;
        let media: Vec<_> = bundle
            .media
            .into_iter()
            .map(|m| json!({"mime": m.mime, "data": STANDARD.encode(m.bytes)}))
            .collect();
        Ok(json!({"profile": bundle.profile, "media": media}))
    })())
}

#[cfg(test)]
mod transfer_tests {
    use super::*;

    #[test]
    fn bundle_bridge_round_trips_profile() {
        let profile = json!({"id":"p","kind":"user_mujer","revision":1,"fields":{"x":"y"}});
        let exported: Value = serde_json::from_str(&export_bundle_json(
            json!({"profile":profile,"media":[]}).to_string(),
        ))
        .unwrap();
        assert_eq!(exported["ok"], true);
        let imported: Value = serde_json::from_str(&import_bundle_json(
            exported["data"]["data"].as_str().unwrap().into(),
        ))
        .unwrap();
        assert_eq!(imported["data"]["profile"], profile);
    }
}
