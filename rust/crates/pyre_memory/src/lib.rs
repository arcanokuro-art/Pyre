//! Huellas de memoria compatibles con el ensamblador Dart original.
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Message {
    pub id: String,
    pub kind: String,
    pub selected_variant: i64,
    pub greeting_variant: Option<i64>,
    pub text: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Checkpoint {
    pub story_id: String,
    pub anchor: usize,
    pub path_hash: String,
    pub content_hash: String,
    pub summary: String,
}

pub fn path_hash(messages: &[Message], anchor: usize) -> Option<String> {
    if anchor >= messages.len() {
        return None;
    }
    let mut result = String::new();
    for message in &messages[..=anchor] {
        result.push_str(&format!("{}:{}|", message.id, message.selected_variant));
    }
    Some(result)
}

fn chain(running: &str, message: &Message) -> String {
    // Dart String.length cuenta unidades UTF-16.
    let id_len = message.id.encode_utf16().count();
    let text_len = message.text.encode_utf16().count();
    let fingerprint = format!(
        "i{id_len}:{}|k:{}|v:{}|g:{}|t{text_len}:{}",
        message.id,
        message.kind,
        message.selected_variant,
        message.greeting_variant.unwrap_or(-1),
        message.text
    );
    format!(
        "{:x}",
        Sha256::digest(format!("{running}\u{1e}{fingerprint}").as_bytes())
    )
}

pub fn content_hash(messages: &[Message], anchor: usize) -> Option<String> {
    if anchor >= messages.len() {
        return None;
    }
    let mut running = String::new();
    for message in &messages[..=anchor] {
        running = chain(&running, message);
    }
    Some(running)
}

/// Los checkpoints antiguos pueden tener huellas vacías. Se conserva la
/// compatibilidad de la base y se exige que el ancla exista en esta historia.
pub fn valid_checkpoints<'a>(
    story_id: &str,
    messages: &[Message],
    checkpoints: &'a [Checkpoint],
) -> Vec<&'a Checkpoint> {
    let mut candidates: Vec<_> = checkpoints
        .iter()
        .filter(|c| c.story_id == story_id && c.anchor < messages.len())
        .collect();
    candidates.sort_by_key(|c| c.anchor);
    let mut valid = Vec::new();
    let mut path = String::new();
    let mut content = String::new();
    let mut cursor = 0;
    for (index, message) in messages.iter().enumerate() {
        if cursor == candidates.len() {
            break;
        }
        path.push_str(&format!("{}:{}|", message.id, message.selected_variant));
        content = chain(&content, message);
        while cursor < candidates.len() && candidates[cursor].anchor == index {
            let c = candidates[cursor];
            if (c.path_hash.is_empty() || c.path_hash == path)
                && (c.content_hash.is_empty() || c.content_hash == content)
            {
                valid.push(c);
            }
            cursor += 1;
        }
    }
    valid
}

/// La base cuenta respuestas duraderas del personaje desde el último ancla.
pub fn should_summarize(
    enabled: bool,
    auto_every: usize,
    story_id: &str,
    messages: &[Message],
    checkpoints: &[Checkpoint],
) -> bool {
    if !enabled || auto_every == 0 {
        return false;
    }
    let valid = valid_checkpoints(story_id, messages, checkpoints);
    let start = valid.last().map_or(0, |c| c.anchor + 1);
    messages[start..]
        .iter()
        .filter(|m| m.kind == "char")
        .count()
        >= auto_every
}

#[cfg(test)]
mod tests {
    use super::*;

    fn messages() -> Vec<Message> {
        vec![Message {
            id: "m1".into(),
            kind: "char".into(),
            selected_variant: 0,
            greeting_variant: None,
            text: "Hola 🌙".into(),
        }]
    }

    #[test]
    fn edits_and_branches_invalidate_checkpoints() {
        let mut m = messages();
        let c = Checkpoint {
            story_id: "s".into(),
            anchor: 0,
            path_hash: path_hash(&m, 0).unwrap(),
            content_hash: content_hash(&m, 0).unwrap(),
            summary: "Inicio".into(),
        };
        assert_eq!(valid_checkpoints("s", &m, &[c.clone()]).len(), 1);
        assert!(valid_checkpoints("otra", &m, &[c.clone()]).is_empty());
        m[0].text.push('!');
        assert!(valid_checkpoints("s", &m, &[c.clone()]).is_empty());
        m[0].text.pop();
        m[0].selected_variant = 1;
        assert!(valid_checkpoints("s", &m, &[c]).is_empty());
    }

    #[test]
    fn matches_dart_utf16_fingerprint() {
        assert_eq!(
            content_hash(&messages(), 0).as_deref(),
            Some("552b5fa442d92b423d1afbfeeff9931631f7e945c71bcb6514da1a396c673968")
        );
    }

    #[test]
    fn only_character_turns_trigger_summary() {
        let mut m = messages();
        m[0].kind = "user".into();
        assert!(!should_summarize(true, 1, "s", &m, &[]));
        m[0].kind = "char".into();
        assert!(should_summarize(true, 1, "s", &m, &[]));
        assert!(!should_summarize(true, 0, "s", &m, &[]));
        assert!(!should_summarize(false, 1, "s", &m, &[]));
    }
}
