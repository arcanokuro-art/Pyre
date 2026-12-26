//! Planificación de contexto con procedencia y presupuesto explícitos.
use pyre_domain::DomainError;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Source {
    Rules,
    Profile,
    State,
    Lore,
    Memory,
    Events,
    History,
    Request,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Segment {
    pub source: Source,
    pub source_id: String,
    pub text: String,
    pub estimated_tokens: usize,
    pub required: bool,
    pub priority: i32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Plan {
    pub segments: Vec<Segment>,
    pub omitted_ids: Vec<String>,
    pub estimated_input_tokens: usize,
    pub reserved_output_tokens: usize,
}

/// Conserva el orden de entrada. Solo descarta segmentos opcionales completos.
/// Las estimaciones y el límite efectivo proceden del adaptador del proveedor.
pub fn plan(
    segments: &[Segment],
    context_limit: usize,
    reserved_output: usize,
) -> Result<Plan, DomainError> {
    let available = context_limit.checked_sub(reserved_output).ok_or_else(|| {
        DomainError::new(
            "presupuesto",
            "La reserva de salida supera el contexto disponible.",
        )
    })?;
    let mut used = 0usize;
    let mut keep = vec![false; segments.len()];
    for (index, segment) in segments.iter().enumerate().filter(|(_, s)| s.required) {
        used = used.checked_add(segment.estimated_tokens).ok_or_else(|| {
            DomainError::new("presupuesto", "El presupuesto de contexto es inválido.")
        })?;
        keep[index] = true;
    }
    if used > available {
        return Err(DomainError::new(
            "contexto_insuficiente",
            "Los datos imprescindibles superan el contexto disponible.",
        ));
    }
    let mut optional: Vec<_> = segments
        .iter()
        .enumerate()
        .filter(|(_, s)| !s.required)
        .collect();
    optional.sort_by_key(|(index, segment)| (std::cmp::Reverse(segment.priority), *index));
    for (index, segment) in optional {
        if let Some(total) = used.checked_add(segment.estimated_tokens) {
            if total <= available {
                keep[index] = true;
                used = total;
            }
        }
    }
    Ok(Plan {
        segments: segments
            .iter()
            .zip(&keep)
            .filter(|(_, keep)| **keep)
            .map(|(s, _)| s.clone())
            .collect(),
        omitted_ids: segments
            .iter()
            .zip(&keep)
            .filter(|(_, keep)| !**keep)
            .map(|(s, _)| s.source_id.clone())
            .collect(),
        estimated_input_tokens: used,
        reserved_output_tokens: reserved_output,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn segment(id: &str, required: bool, priority: i32) -> Segment {
        Segment {
            source: Source::History,
            source_id: id.into(),
            text: id.into(),
            estimated_tokens: 4,
            required,
            priority,
        }
    }

    #[test]
    fn preserves_required_and_chronological_order() {
        let segments = [
            segment("a", false, 1),
            segment("b", true, 0),
            segment("c", false, 9),
        ];
        let p = plan(&segments, 10, 2).unwrap();
        assert_eq!(
            p.segments
                .iter()
                .map(|s| s.source_id.as_str())
                .collect::<Vec<_>>(),
            ["b", "c"]
        );
        assert_eq!(p.omitted_ids, ["a"]);
    }

    #[test]
    fn refuses_to_truncate_required_data() {
        assert!(plan(&[segment("a", true, 0)], 4, 1).is_err());
        assert!(plan(&[], 1, 2).is_err());
    }
}
