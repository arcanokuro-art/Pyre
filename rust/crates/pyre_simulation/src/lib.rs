//! Simulación de eventos discretos. El texto libre nunca modifica el perfil.
use pyre_domain::{DomainError, ProfileKind, StoryScope};
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Mode {
    Classic,
    Dynamic,
    Autonomous,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Actor {
    pub kind: ProfileKind,
    pub activity: Option<String>,
    pub known_evidence: BTreeSet<String>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Event {
    pub id: String,
    pub actor_id: String,
    pub participants: Vec<String>,
    pub narrative_tick: u64,
    pub description: String,
    pub evidence_ids: Vec<String>,
    pub activity: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Snapshot {
    pub scope: StoryScope,
    pub revision: u64,
    pub narrative_tick: u64,
    pub paused: bool,
    pub actors: BTreeMap<String, Actor>,
    pub events: BTreeMap<String, Event>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Advance {
    pub scope: StoryScope,
    pub base_revision: u64,
    pub mode: Mode,
    pub authorized: bool,
    pub trigger: Option<String>,
    pub max_events: usize,
    pub events: Vec<Event>,
}

/// Valida el lote completo antes de devolver un nuevo estado.
/// El llamador persiste el resultado mediante comparación de revisión.
pub fn advance(snapshot: &Snapshot, request: &Advance) -> Result<Snapshot, DomainError> {
    let error = |code, message| DomainError::new(code, message);
    snapshot.scope.validate()?;
    if snapshot.scope != request.scope {
        return Err(error(
            "ambito_distinto",
            "La propuesta pertenece a otra historia o rama.",
        ));
    }
    if snapshot.paused || !request.authorized {
        return Err(error(
            "simulacion_pausada",
            "La simulación requiere autorización y debe estar activa.",
        ));
    }
    if request.mode == Mode::Classic && !request.events.is_empty() {
        return Err(error(
            "modo_clasico",
            "El modo clásico no genera eventos auxiliares.",
        ));
    }
    if request.mode == Mode::Dynamic
        && !request.events.is_empty()
        && request.trigger.as_deref().unwrap_or("").trim().is_empty()
    {
        return Err(error(
            "sin_activador",
            "El modo dinámico requiere un desencadenante.",
        ));
    }
    if request.events.len() > request.max_events {
        return Err(error(
            "presupuesto",
            "La propuesta excede el presupuesto de eventos.",
        ));
    }
    let mut ids = BTreeSet::new();
    if request
        .events
        .iter()
        .any(|e| e.id.trim().is_empty() || !ids.insert(e.id.clone()))
    {
        return Err(error(
            "id_evento",
            "Los eventos requieren identificadores únicos.",
        ));
    }
    // Un reintento idéntico ya aplicado no cambia el estado.
    if !request.events.is_empty()
        && request
            .events
            .iter()
            .all(|e| snapshot.events.get(&e.id) == Some(e))
    {
        return Ok(snapshot.clone());
    }
    if snapshot.revision != request.base_revision {
        return Err(error(
            "revision_desfasada",
            "El estado cambió. Actualiza la propuesta.",
        ));
    }
    let mut next = snapshot.clone();
    for event in &request.events {
        if next.events.contains_key(&event.id) {
            return Err(error(
                "evento_conflictivo",
                "El identificador de evento ya existe.",
            ));
        }
        let actor = next.actors.get(&event.actor_id).ok_or_else(|| {
            error(
                "actor_desconocido",
                "El personaje no pertenece a esta historia.",
            )
        })?;
        if !actor.kind.is_character() {
            return Err(error(
                "control_usuario",
                "Las decisiones de la persona corresponden al usuario.",
            ));
        }
        if event
            .participants
            .iter()
            .any(|id| !next.actors.contains_key(id))
        {
            return Err(error("participante", "Hay un participante desconocido."));
        }
        if event
            .evidence_ids
            .iter()
            .any(|id| !actor.known_evidence.contains(id))
        {
            return Err(error(
                "conocimiento",
                "El personaje no dispone de esa evidencia.",
            ));
        }
        if event.narrative_tick < next.narrative_tick {
            return Err(error(
                "cronologia",
                "El evento retrocede el tiempo narrativo.",
            ));
        }
        if event.description.trim().is_empty()
            || event
                .activity
                .as_deref()
                .is_some_and(|a| a.trim().is_empty())
        {
            return Err(error(
                "evento_invalido",
                "La descripción o actividad del evento es inválida.",
            ));
        }
        if let Some(activity) = &event.activity {
            next.actors.get_mut(&event.actor_id).unwrap().activity = Some(activity.clone());
        }
        next.narrative_tick = event.narrative_tick;
        next.events.insert(event.id.clone(), event.clone());
    }
    if !request.events.is_empty() {
        next.revision = next
            .revision
            .checked_add(1)
            .ok_or_else(|| error("revision_invalida", "Se alcanzó el límite de revisión."))?;
    }
    Ok(next)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fixture() -> (Snapshot, Advance) {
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
                    known_evidence: BTreeSet::from(["m".into()]),
                },
            ),
            (
                "u".into(),
                Actor {
                    kind: ProfileKind::UserMujer,
                    activity: None,
                    known_evidence: BTreeSet::new(),
                },
            ),
        ]);
        let snapshot = Snapshot {
            scope: scope.clone(),
            revision: 0,
            narrative_tick: 0,
            paused: false,
            actors,
            events: BTreeMap::new(),
        };
        let event = Event {
            id: "e".into(),
            actor_id: "c".into(),
            participants: vec!["u".into()],
            narrative_tick: 1,
            description: "Lee un libro".into(),
            evidence_ids: vec!["m".into()],
            activity: Some("leer".into()),
        };
        let request = Advance {
            scope,
            base_revision: 0,
            mode: Mode::Dynamic,
            authorized: true,
            trigger: Some("m".into()),
            max_events: 2,
            events: vec![event],
        };
        (snapshot, request)
    }

    #[test]
    fn applies_and_retries_without_duplication() {
        let (s, r) = fixture();
        let next = advance(&s, &r).unwrap();
        assert_eq!(next.revision, 1);
        assert_eq!(next.actors["c"].activity.as_deref(), Some("leer"));
        assert_eq!(advance(&next, &r).unwrap(), next);
        assert_eq!(s.revision, 0);
    }

    #[test]
    fn rejects_cross_branch_and_stale_proposals() {
        let (s, mut r) = fixture();
        r.scope.branch_id = "otra".into();
        assert_eq!(advance(&s, &r).unwrap_err().code, "ambito_distinto");
        r.scope = s.scope.clone();
        r.base_revision = 8;
        assert_eq!(advance(&s, &r).unwrap_err().code, "revision_desfasada");
    }

    #[test]
    fn rejects_user_control_and_unknown_evidence_atomically() {
        let (s, mut r) = fixture();
        let mut invalid = r.events[0].clone();
        invalid.id = "e2".into();
        invalid.actor_id = "u".into();
        r.events.push(invalid);
        assert_eq!(advance(&s, &r).unwrap_err().code, "control_usuario");
        assert!(s.events.is_empty());
        r.events.pop();
        r.events[0].evidence_ids = vec!["secreto".into()];
        assert_eq!(advance(&s, &r).unwrap_err().code, "conocimiento");
    }

    #[test]
    fn enforces_mode_budget_pause_and_time() {
        let (mut s, mut r) = fixture();
        r.mode = Mode::Classic;
        assert_eq!(advance(&s, &r).unwrap_err().code, "modo_clasico");
        r.mode = Mode::Dynamic;
        r.max_events = 0;
        assert_eq!(advance(&s, &r).unwrap_err().code, "presupuesto");
        r.max_events = 2;
        s.paused = true;
        assert_eq!(advance(&s, &r).unwrap_err().code, "simulacion_pausada");
        s.paused = false;
        s.narrative_tick = 2;
        assert_eq!(advance(&s, &r).unwrap_err().code, "cronologia");
    }
}
