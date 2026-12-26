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

/// Una posibilidad propuesta por el narrador o por una regla explícita del mundo.
/// La prioridad solo ordena propuestas ya conocidas.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Candidate {
    pub event: Event,
    pub priority: i32,
    pub trigger: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PlanningRequest {
    pub scope: StoryScope,
    pub base_revision: u64,
    pub mode: Mode,
    pub authorized: bool,
    pub trigger: Option<String>,
    pub max_events: usize,
    pub candidates: Vec<Candidate>,
}

/// Prepara un lote determinista y limitado. Cada candidato se valida con las
/// mismas reglas que su aplicación. El llamador decide si confirma el lote.
pub fn plan(snapshot: &Snapshot, request: &PlanningRequest) -> Result<Advance, DomainError> {
    let mut proposal = Advance {
        scope: request.scope.clone(),
        base_revision: request.base_revision,
        mode: request.mode,
        authorized: request.authorized,
        trigger: request.trigger.clone(),
        max_events: request.max_events.min(32),
        events: Vec::new(),
    };
    // La autorización y el ámbito se comprueban también cuando no hay eventos.
    advance(snapshot, &proposal)?;
    if snapshot.revision != request.base_revision {
        return Err(DomainError::new(
            "revision_desfasada",
            "El estado cambió. Actualiza la propuesta.",
        ));
    }
    if request.mode == Mode::Classic {
        return Ok(proposal);
    }
    if request.candidates.len() > 4096 {
        return Err(DomainError::new(
            "presupuesto",
            "Hay demasiados candidatos para una sola planificación.",
        ));
    }
    let mut candidates: Vec<&Candidate> = request.candidates.iter().collect();
    candidates.sort_by(|a, b| {
        a.event
            .narrative_tick
            .cmp(&b.event.narrative_tick)
            .then_with(|| b.priority.cmp(&a.priority))
            .then_with(|| a.event.id.cmp(&b.event.id))
    });
    let mut seen = BTreeSet::new();
    for candidate in candidates {
        if proposal.events.len() >= proposal.max_events {
            break;
        }
        if request.mode == Mode::Dynamic
            && (request.trigger.as_deref().unwrap_or("").trim().is_empty()
                || candidate.trigger != request.trigger)
        {
            continue;
        }
        if snapshot.events.contains_key(&candidate.event.id)
            || !seen.insert(candidate.event.id.clone())
        {
            continue;
        }
        proposal.events.push(candidate.event.clone());
        if advance(snapshot, &proposal).is_err() {
            proposal.events.pop();
        }
    }
    Ok(proposal)
}

#[cfg(test)]
mod planner_tests {
    use super::*;

    fn fixture() -> (Snapshot, PlanningRequest) {
        let scope = StoryScope {
            story_id: "historia".into(),
            branch_id: "rama".into(),
        };
        let snapshot = Snapshot {
            scope: scope.clone(),
            revision: 2,
            narrative_tick: 3,
            paused: false,
            actors: BTreeMap::from([
                (
                    "char".into(),
                    Actor {
                        kind: ProfileKind::CharMujer,
                        activity: None,
                        known_evidence: BTreeSet::from(["pista".into()]),
                    },
                ),
                (
                    "user".into(),
                    Actor {
                        kind: ProfileKind::UserHombre,
                        activity: None,
                        known_evidence: BTreeSet::new(),
                    },
                ),
            ]),
            events: BTreeMap::new(),
        };
        let event = Event {
            id: "a".into(),
            actor_id: "char".into(),
            participants: vec!["user".into()],
            narrative_tick: 4,
            description: "Lee una carta".into(),
            evidence_ids: vec!["pista".into()],
            activity: None,
        };
        let request = PlanningRequest {
            scope,
            base_revision: 2,
            mode: Mode::Dynamic,
            authorized: true,
            trigger: Some("pista".into()),
            max_events: 1,
            candidates: vec![Candidate {
                event,
                priority: 1,
                trigger: Some("pista".into()),
            }],
        };
        (snapshot, request)
    }

    #[test]
    fn selects_valid_candidates_without_changing_state() {
        let (snapshot, mut request) = fixture();
        let mut invalid = request.candidates[0].clone();
        invalid.event.id = "invalido".into();
        invalid.event.actor_id = "user".into();
        invalid.priority = 100;
        request.candidates.push(invalid);
        let proposal = plan(&snapshot, &request).unwrap();
        assert_eq!(proposal.events.len(), 1);
        assert_eq!(proposal.events[0].id, "a");
        assert!(snapshot.events.is_empty());
        assert_eq!(advance(&snapshot, &proposal).unwrap().revision, 3);
    }

    #[test]
    fn modes_and_budget_are_respected() {
        let (snapshot, mut request) = fixture();
        request.mode = Mode::Classic;
        assert!(plan(&snapshot, &request).unwrap().events.is_empty());
        request.mode = Mode::Dynamic;
        request.trigger = Some("otra".into());
        assert!(plan(&snapshot, &request).unwrap().events.is_empty());
        request.mode = Mode::Autonomous;
        assert_eq!(plan(&snapshot, &request).unwrap().events.len(), 1);
        request.max_events = 0;
        assert!(plan(&snapshot, &request).unwrap().events.is_empty());
    }

    #[test]
    fn rejects_paused_or_stale_requests() {
        let (mut snapshot, mut request) = fixture();
        request.base_revision = 1;
        assert_eq!(
            plan(&snapshot, &request).unwrap_err().code,
            "revision_desfasada"
        );
        request.base_revision = 2;
        snapshot.paused = true;
        assert_eq!(
            plan(&snapshot, &request).unwrap_err().code,
            "simulacion_pausada"
        );
    }
}

/// Regla explícita del mundo. Su texto y sus condiciones proceden del perfil
/// autorizado. El planificador no infiere decisiones para la persona del usuario.
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ScheduleRule {
    pub id: String,
    pub actor_id: String,
    pub participants: Vec<String>,
    pub first_tick: u64,
    pub interval: Option<u64>,
    pub required_evidence: Vec<String>,
    pub trigger: Option<String>,
    pub description: String,
    pub activity: Option<String>,
    pub priority: i32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ScheduleRequest {
    pub scope: StoryScope,
    pub base_revision: u64,
    pub mode: Mode,
    pub authorized: bool,
    pub trigger: Option<String>,
    pub through_tick: u64,
    pub max_events: usize,
    pub rules: Vec<ScheduleRule>,
}

/// Ejecuta una sola iteración solicitada. No crea tareas de fondo. Cada regla
/// aporta como máximo un evento por iteración y puede repetirse si lo declara.
pub fn schedule(snapshot: &Snapshot, request: &ScheduleRequest) -> Result<Advance, DomainError> {
    let invalid = || DomainError::new("regla_invalida", "La regla de simulación es inválida.");
    if request.through_tick < snapshot.narrative_tick || request.rules.len() > 256 {
        return Err(invalid());
    }
    let mut ids = BTreeSet::new();
    let mut candidates = Vec::new();
    for rule in &request.rules {
        if rule.id.is_empty()
            || rule.id.len() > 80
            || !rule
                .id
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-')
            || !ids.insert(rule.id.clone())
            || rule.interval == Some(0)
            || rule.description.trim().is_empty()
        {
            return Err(invalid());
        }
        let Some(actor) = snapshot.actors.get(&rule.actor_id) else {
            continue;
        };
        if !actor.kind.is_character()
            || rule
                .required_evidence
                .iter()
                .any(|e| !actor.known_evidence.contains(e))
        {
            continue;
        }
        let mut tick = rule.first_tick;
        // El intervalo avanza mediante aritmética acotada, sin recorrer el tiempo.
        if tick < snapshot.narrative_tick {
            let Some(interval) = rule.interval else {
                continue;
            };
            let delta = snapshot.narrative_tick - tick;
            let steps = delta / interval + u64::from(delta % interval != 0);
            let Some(next) = interval
                .checked_mul(steps)
                .and_then(|n| tick.checked_add(n))
            else {
                continue;
            };
            tick = next;
        }
        let event_id = |t| format!("schedule:{}:{t}", rule.id);
        if snapshot.events.contains_key(&event_id(tick)) {
            let Some(interval) = rule.interval else {
                continue;
            };
            let Some(next) = tick.checked_add(interval) else {
                continue;
            };
            tick = next;
        }
        if tick > request.through_tick {
            continue;
        }
        candidates.push(Candidate {
            event: Event {
                id: event_id(tick),
                actor_id: rule.actor_id.clone(),
                participants: rule.participants.clone(),
                narrative_tick: tick,
                description: rule.description.clone(),
                evidence_ids: rule.required_evidence.clone(),
                activity: rule.activity.clone(),
            },
            priority: rule.priority,
            trigger: rule.trigger.clone(),
        });
    }
    plan(
        snapshot,
        &PlanningRequest {
            scope: request.scope.clone(),
            base_revision: request.base_revision,
            mode: request.mode,
            authorized: request.authorized,
            trigger: request.trigger.clone(),
            max_events: request.max_events,
            candidates,
        },
    )
}

#[cfg(test)]
mod schedule_tests {
    use super::*;

    #[test]
    fn schedules_explicit_rules_without_controlling_the_user() {
        let scope = StoryScope {
            story_id: "s".into(),
            branch_id: "b".into(),
        };
        let snapshot = Snapshot {
            scope: scope.clone(),
            revision: 0,
            narrative_tick: 0,
            paused: false,
            actors: BTreeMap::from([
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
            ]),
            events: BTreeMap::new(),
        };
        let rule = ScheduleRule {
            id: "leer".into(),
            actor_id: "c".into(),
            participants: vec!["u".into()],
            first_tick: 2,
            interval: Some(3),
            required_evidence: vec![],
            trigger: Some("carta".into()),
            description: "Lee la carta".into(),
            activity: Some("leer".into()),
            priority: 1,
        };
        let mut user_rule = rule.clone();
        user_rule.id = "usuario".into();
        user_rule.actor_id = "u".into();
        let mut request = ScheduleRequest {
            scope,
            base_revision: 0,
            mode: Mode::Dynamic,
            authorized: true,
            trigger: Some("carta".into()),
            through_tick: 2,
            max_events: 2,
            rules: vec![rule, user_rule],
        };
        let proposal = schedule(&snapshot, &request).unwrap();
        assert_eq!(proposal.events.len(), 1);
        let next = advance(&snapshot, &proposal).unwrap();
        request.base_revision = next.revision;
        request.through_tick = 5;
        let later = schedule(&next, &request).unwrap();
        assert_eq!(later.events[0].narrative_tick, 5);
        request.authorized = false;
        assert!(schedule(&next, &request).is_err());
    }
}
