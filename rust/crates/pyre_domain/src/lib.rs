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
