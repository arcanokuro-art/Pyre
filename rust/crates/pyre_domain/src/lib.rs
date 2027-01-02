//! Contratos independientes de la interfaz y del almacenamiento.
use serde::{Deserialize, Serialize};
use serde_json::Value;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ProfileKind {
    CharHombre,
    CharMujer,
    UserHombre,
    UserMujer,
}

impl ProfileKind {
    pub fn is_character(self) -> bool {
        matches!(self, Self::CharHombre | Self::CharMujer)
    }
}

/// Los campos originales se conservan íntegros durante la migración.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Profile {
    pub id: String,
    pub kind: ProfileKind,
    pub revision: u64,
    pub fields: Value,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DomainError {
    pub code: String,
    pub message: String,
}

impl DomainError {
    pub fn new(code: &str, message: &str) -> Self {
        Self {
            code: code.into(),
            message: message.into(),
        }
    }
}

// El inventario aprobado es la única fuente de opciones fijas. No se
// transforman campos desconocidos ni valores de perfiles antiguos.
pub fn fixed_fields(kind: ProfileKind) -> Vec<(String, Value)> {
    use std::sync::OnceLock;
    static SCHEMA: OnceLock<Value> = OnceLock::new();
    let schema = SCHEMA.get_or_init(|| {
        serde_json::from_str(include_str!("../../../../assets/rebuild/creadores.json"))
            .expect("El inventario de creadores debe ser JSON válido")
    });
    let key = match kind {
        ProfileKind::CharHombre => "char_hombre",
        ProfileKind::CharMujer => "char_mujer",
        ProfileKind::UserHombre => "user_hombre",
        ProfileKind::UserMujer => "user_mujer",
    };
    let mut result = Vec::new();
    if let Some(sections) = schema[key]["sections"].as_array() {
        for section in sections {
            if let Some(fields) = section["fields"].as_array() {
                for field in fields {
                    if field["type"] != "fixed" && field["disabled"] != true {
                        continue;
                    }
                    let value = field.get("default").filter(|v| !v.is_null())
                        .or_else(|| field["options"].as_array()?.first()?.get("value"));
                    if let (Some(path), Some(value)) = (field["key"].as_str(), value) {
                        result.push((path.to_owned(), value.clone()));
                    }
                }
            }
        }
    }
    result
}

fn field_at<'a>(fields: &'a Value, path: &str) -> Option<&'a Value> {
    path.split('.').try_fold(fields, |value, part| value.get(part))
}

impl Profile {
    pub fn validate(&self) -> Result<(), DomainError> {
        if self.id.trim().is_empty() {
            return Err(DomainError::new(
                "id_invalido",
                "El identificador del perfil está vacío.",
            ));
        }
        if self.revision == 0 {
            return Err(DomainError::new(
                "revision_invalida",
                "La revisión debe ser mayor que cero.",
            ));
        }
        if !self.fields.is_object() {
            return Err(DomainError::new(
                "campos_invalidos",
                "Los campos del perfil deben ser un objeto JSON.",
            ));
        }
        for (path, expected) in fixed_fields(self.kind) {
            // Los perfiles anteriores pueden omitir el campo. Si existe,
            // debe respetar el valor de la plantilla aprobada.
            if let Some(value) = field_at(&self.fields, &path) {
                if value != &expected {
                    return Err(DomainError::new(
                        "campo_fijo_invalido",
                        "Un campo fijo del perfil no coincide con su plantilla.",
                    ));
                }
            }
        }
        Ok(())
    }
}

/// Una historia y su rama forman conjuntamente el ámbito de los datos narrativos.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct StoryScope {
    pub story_id: String,
    pub branch_id: String,
}

impl StoryScope {
    pub fn validate(&self) -> Result<(), DomainError> {
        if self.story_id.trim().is_empty() || self.branch_id.trim().is_empty() {
            return Err(DomainError::new(
                "ambito_invalido",
                "La historia y la rama son obligatorias.",
            ));
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn preserves_unknown_fields_and_distinguishes_kinds() {
        let p = Profile {
            id: "p".into(),
            kind: ProfileKind::UserMujer,
            revision: 1,
            fields: json!({"campo_original": {"valor": [1, 2]}}),
        };
        assert!(p.validate().is_ok());
        let copy: Profile = serde_json::from_str(&serde_json::to_string(&p).unwrap()).unwrap();
        assert_eq!(p, copy);
        assert!(!p.kind.is_character());
        assert!(ProfileKind::CharHombre.is_character());
    }

    #[test]
    fn enforces_only_approved_fixed_values() {
        let mut p = Profile {
            id: "p".into(), kind: ProfileKind::CharHombre, revision: 1,
            fields: json!({"identidad": {"genero": "hombre", "orientacion": "heterosexual"},
                "extension": {"valor": 7}}),
        };
        assert!(p.validate().is_ok());
        p.fields["identidad"]["genero"] = json!("mujer");
        assert_eq!(p.validate().unwrap_err().code, "campo_fijo_invalido");
        p.kind = ProfileKind::CharMujer;
        assert!(p.validate().is_ok());
    }

    #[test]
    fn rejects_invalid_profile() {
        let p = Profile {
            id: " ".into(),
            kind: ProfileKind::CharMujer,
            revision: 1,
            fields: json!({}),
        };
        assert_eq!(p.validate().unwrap_err().code, "id_invalido");
    }
}
