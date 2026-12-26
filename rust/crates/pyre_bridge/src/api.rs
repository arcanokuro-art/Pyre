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
    DomainError::new("json_invalido", "El documento JSON no cumple el contrato esperado.")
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
