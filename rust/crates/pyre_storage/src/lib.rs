//! Persistencia local transaccional. Las credenciales nunca se guardan aquí.
use pyre_domain::{DomainError, Profile, StoryScope};
use pyre_simulation::{advance, Advance, Snapshot};
use rusqlite::{params, Connection, OptionalExtension, TransactionBehavior};
use std::path::Path;

pub struct Store {
    connection: Connection,
}

fn db_error(_: impl std::fmt::Display) -> DomainError {
    DomainError::new(
        "almacenamiento",
        "No se pudo completar la operación de almacenamiento.",
    )
}
fn conflict() -> DomainError {
    DomainError::new(
        "revision_desfasada",
        "El registro cambió. Recarga antes de guardar.",
    )
}

impl Store {
    pub fn open(path: &Path) -> Result<Self, DomainError> {
        Self::initialize(Connection::open(path).map_err(db_error)?)
    }

    pub fn in_memory() -> Result<Self, DomainError> {
        Self::initialize(Connection::open_in_memory().map_err(db_error)?)
    }

    fn initialize(mut connection: Connection) -> Result<Self, DomainError> {
        connection
            .pragma_update(None, "foreign_keys", "ON")
            .map_err(db_error)?;
        let version: u32 = connection
            .pragma_query_value(None, "user_version", |r| r.get(0))
            .map_err(db_error)?;
        if version > 1 {
            return Err(DomainError::new(
                "version_futura",
                "La base de datos requiere una versión más reciente.",
            ));
        }
        if version == 0 {
            let tx = connection.transaction().map_err(db_error)?;
            tx.execute_batch(
                "
                CREATE TABLE profiles (
                    id TEXT PRIMARY KEY NOT NULL,
                    revision INTEGER NOT NULL CHECK(revision > 0),
                    document TEXT NOT NULL
                );
                CREATE TABLE profile_revisions (
                    profile_id TEXT NOT NULL REFERENCES profiles(id),
                    revision INTEGER NOT NULL,
                    document TEXT NOT NULL,
                    PRIMARY KEY(profile_id, revision)
                );
                CREATE TABLE narrative_snapshots (
                    story_id TEXT NOT NULL,
                    branch_id TEXT NOT NULL,
                    revision INTEGER NOT NULL CHECK(revision >= 0),
                    document TEXT NOT NULL,
                    PRIMARY KEY(story_id, branch_id)
                );
                PRAGMA user_version = 1;
            ",
            )
            .map_err(db_error)?;
            tx.commit().map_err(db_error)?;
        }
        Ok(Self { connection })
    }

    pub fn load_profile(&self, id: &str) -> Result<Option<Profile>, DomainError> {
        let raw: Option<String> = self
            .connection
            .query_row("SELECT document FROM profiles WHERE id = ?1", [id], |r| {
                r.get(0)
            })
            .optional()
            .map_err(db_error)?;
        raw.map(|s| serde_json::from_str(&s).map_err(db_error))
            .transpose()
    }

    /// Para crear, expected_revision es cero. Cada escritura conserva la revisión anterior.
    pub fn save_profile(
        &mut self,
        profile: &Profile,
        expected_revision: u64,
    ) -> Result<(), DomainError> {
        profile.validate()?;
        if expected_revision.checked_add(1) != Some(profile.revision)
            || profile.revision > i64::MAX as u64
        {
            return Err(conflict());
        }
        let raw = serde_json::to_string(profile).map_err(db_error)?;
        let tx = self
            .connection
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(db_error)?;
        let previous: Option<String> = tx
            .query_row("SELECT document FROM profiles WHERE id = ?1", [&profile.id], |r| r.get(0))
            .optional()
            .map_err(db_error)?;
        if let Some(previous) = previous {
            let previous: Profile = serde_json::from_str(&previous).map_err(db_error)?;
            if previous.kind != profile.kind {
                return Err(DomainError::new(
                    "tipo_inmutable",
                    "El tipo del perfil no se puede cambiar al guardar una revisión.",
                ));
            }
            // Un campo fijo ya guardado no puede desaparecer al editar.
            let previous_fields = previous.fields;
            for (path, _) in pyre_domain::fixed_fields(profile.kind) {
                let get = |value: &serde_json::Value| {
                    path.split('.').try_fold(value.clone(), |v, part| v.get(part).cloned())
                };
                if get(&previous_fields).is_some() && get(&profile.fields).is_none() {
                    return Err(DomainError::new(
                        "campo_fijo_ausente",
                        "No se puede quitar un campo fijo del perfil.",
                    ));
                }
            }
        }
        let current: Option<u64> = tx
            .query_row(
                "SELECT revision FROM profiles WHERE id = ?1",
                [&profile.id],
                |r| r.get(0),
            )
            .optional()
            .map_err(db_error)?;
        if current.unwrap_or(0) != expected_revision {
            return Err(conflict());
        }
        tx.execute(
            "INSERT INTO profiles(id, revision, document) VALUES (?1, ?2, ?3)
            ON CONFLICT(id) DO UPDATE SET revision=excluded.revision, document=excluded.document",
            params![profile.id, profile.revision, raw],
        )
        .map_err(db_error)?;
        tx.execute(
            "INSERT INTO profile_revisions(profile_id, revision, document) VALUES (?1, ?2, ?3)",
            params![profile.id, profile.revision, raw],
        )
        .map_err(db_error)?;
        tx.commit().map_err(db_error)
    }

    pub fn create_snapshot(&mut self, snapshot: &Snapshot) -> Result<(), DomainError> {
        snapshot.scope.validate()?;
        if snapshot.revision != 0 || !snapshot.events.is_empty() {
            return Err(DomainError::new(
                "estado_inicial",
                "El estado inicial debe tener revisión cero y ningún evento.",
            ));
        }
        let raw = serde_json::to_string(snapshot).map_err(db_error)?;
        self.connection.execute(
            "INSERT INTO narrative_snapshots(story_id, branch_id, revision, document) VALUES (?1, ?2, 0, ?3)",
            params![snapshot.scope.story_id, snapshot.scope.branch_id, raw]).map_err(db_error)?;
        Ok(())
    }

    pub fn load_snapshot(&self, scope: &StoryScope) -> Result<Option<Snapshot>, DomainError> {
        scope.validate()?;
        let raw: Option<String> = self
            .connection
            .query_row(
                "SELECT document FROM narrative_snapshots WHERE story_id=?1 AND branch_id=?2",
                params![scope.story_id, scope.branch_id],
                |r| r.get(0),
            )
            .optional()
            .map_err(db_error)?;
        raw.map(|s| serde_json::from_str(&s).map_err(db_error))
            .transpose()
    }

    /// Lee, valida y guarda dentro de una misma transacción de escritura.
    pub fn advance(&mut self, request: &Advance) -> Result<Snapshot, DomainError> {
        request.scope.validate()?;
        let tx = self
            .connection
            .transaction_with_behavior(TransactionBehavior::Immediate)
            .map_err(db_error)?;
        let raw: String = tx
            .query_row(
                "SELECT document FROM narrative_snapshots WHERE story_id=?1 AND branch_id=?2",
                params![request.scope.story_id, request.scope.branch_id],
                |r| r.get(0),
            )
            .optional()
            .map_err(db_error)?
            .ok_or_else(|| {
                DomainError::new("historia_ausente", "No existe esta historia o rama.")
            })?;
        let snapshot: Snapshot = serde_json::from_str(&raw).map_err(db_error)?;
        let next = advance(&snapshot, request)?;
        if next.revision > i64::MAX as u64 {
            return Err(conflict());
        }
        let encoded = serde_json::to_string(&next).map_err(db_error)?;
        let changed = tx
            .execute(
                "UPDATE narrative_snapshots SET revision=?1, document=?2
             WHERE story_id=?3 AND branch_id=?4 AND revision=?5",
                params![
                    next.revision,
                    encoded,
                    request.scope.story_id,
                    request.scope.branch_id,
                    snapshot.revision
                ],
            )
            .map_err(db_error)?;
        if changed != 1 {
            return Err(conflict());
        }
        tx.commit().map_err(db_error)?;
        Ok(next)
    }

    /// SQLite crea una copia consistente en un archivo nuevo.
    pub fn backup(&self, destination: &Path) -> Result<(), DomainError> {
        if destination.exists() {
            return Err(DomainError::new(
                "destino_existente",
                "El archivo de copia ya existe.",
            ));
        }
        let path = destination
            .to_str()
            .ok_or_else(|| DomainError::new("ruta_invalida", "La ruta no es válida."))?;
        self.connection
            .execute("VACUUM INTO ?1", [path])
            .map_err(db_error)?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use pyre_domain::ProfileKind;
    use serde_json::json;
    use std::collections::BTreeMap;

    #[test]
    fn profile_revisions_are_atomic_and_preserve_fields() {
        let mut db = Store::in_memory().unwrap();
        let mut p = Profile {
            id: "p".into(),
            kind: ProfileKind::CharMujer,
            revision: 1,
            fields: json!({"original": [1, 2]}),
        };
        db.save_profile(&p, 0).unwrap();
        assert!(db.save_profile(&p, 0).is_err());
        p.revision = 2;
        p.fields = json!({"original": [1, 2], "otro": true});
        db.save_profile(&p, 1).unwrap();
        assert_eq!(db.load_profile("p").unwrap(), Some(p));
        let count: u32 = db
            .connection
            .query_row("SELECT count(*) FROM profile_revisions", [], |r| r.get(0))
            .unwrap();
        assert_eq!(count, 2);
    }

    #[test]
    fn rejects_kind_changes_and_removal_of_fixed_fields() {
        let mut db = Store::in_memory().unwrap();
        let mut p = Profile {
            id: "p".into(), kind: ProfileKind::CharHombre, revision: 1,
            fields: json!({"identidad": {"genero": "hombre", "orientacion": "heterosexual"}}),
        };
        db.save_profile(&p, 0).unwrap();
        p.revision = 2;
        p.kind = ProfileKind::CharMujer;
        assert_eq!(db.save_profile(&p, 1).unwrap_err().code, "tipo_inmutable");
        p.kind = ProfileKind::CharHombre;
        p.fields = json!({"identidad": {"genero": "hombre"}});
        assert_eq!(db.save_profile(&p, 1).unwrap_err().code, "campo_fijo_ausente");
        assert_eq!(db.load_profile("p").unwrap().unwrap().revision, 1);
    }

    #[test]
    fn snapshots_are_scoped() {
        let mut db = Store::in_memory().unwrap();
        let scope = StoryScope {
            story_id: "s".into(),
            branch_id: "b".into(),
        };
        let snapshot = Snapshot {
            scope: scope.clone(),
            revision: 0,
            narrative_tick: 0,
            paused: false,
            actors: BTreeMap::new(),
            events: BTreeMap::new(),
        };
        db.create_snapshot(&snapshot).unwrap();
        assert_eq!(db.load_snapshot(&scope).unwrap(), Some(snapshot));
        let other = StoryScope {
            story_id: "s".into(),
            branch_id: "otra".into(),
        };
        assert!(db.load_snapshot(&other).unwrap().is_none());
    }

    #[test]
    fn invalid_simulation_does_not_persist_partial_events() {
        use pyre_simulation::{Actor, Event, Mode};
        use std::collections::BTreeSet;
        let mut db = Store::in_memory().unwrap();
        let scope = StoryScope {
            story_id: "s".into(),
            branch_id: "b".into(),
        };
        let actors = BTreeMap::from([
            (
                "c".into(),
                Actor {
                    kind: ProfileKind::CharHombre,
                    activity: None,
                    known_evidence: BTreeSet::new(),
                },
            ),
            (
                "u".into(),
                Actor {
                    kind: ProfileKind::UserHombre,
                    activity: None,
                    known_evidence: BTreeSet::new(),
                },
            ),
        ]);
        let initial = Snapshot {
            scope: scope.clone(),
            revision: 0,
            narrative_tick: 0,
            paused: false,
            actors,
            events: BTreeMap::new(),
        };
        db.create_snapshot(&initial).unwrap();
        let event = Event {
            id: "e".into(),
            actor_id: "c".into(),
            participants: vec![],
            narrative_tick: 1,
            description: "Lee".into(),
            evidence_ids: vec![],
            activity: Some("leer".into()),
        };
        let mut invalid = event.clone();
        invalid.id = "e2".into();
        invalid.actor_id = "u".into();
        let request = Advance {
            scope: scope.clone(),
            base_revision: 0,
            mode: Mode::Autonomous,
            authorized: true,
            trigger: None,
            max_events: 2,
            events: vec![event, invalid],
        };
        assert!(db.advance(&request).is_err());
        assert_eq!(db.load_snapshot(&scope).unwrap(), Some(initial));
    }
}
