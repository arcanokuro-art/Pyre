//! Activación contextual de entradas vinculadas a una conversación.
use regex::Regex;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum SelectiveLogic {
    AndAny,
    AndAll,
    NotAny,
    NotAll,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Entry {
    pub id: String,
    pub enabled: bool,
    pub constant: bool,
    pub keys: Vec<String>,
    pub secondary_keys: Vec<String>,
    pub selective_logic: SelectiveLogic,
    pub case_sensitive: bool,
    pub whole_words: bool,
    pub use_probability: bool,
    pub probability: u32,
    pub order: i32,
    pub content: String,
}

fn ascii_word(byte: u8) -> bool {
    byte.is_ascii_alphanumeric()
}

fn matches_key(text: &str, key: &str, sensitive: bool, whole: bool) -> bool {
    if key.is_empty() {
        return false;
    }
    let pattern = if sensitive {
        regex::escape(key)
    } else {
        format!("(?i:{})", regex::escape(key))
    };
    let Ok(regex) = Regex::new(&pattern) else {
        return false;
    };
    let matched = regex.find_iter(text).any(|m| {
        if !whole {
            return true;
        }
        let bytes = text.as_bytes();
        (m.start() == 0 || !ascii_word(bytes[m.start() - 1]))
            && (m.end() == bytes.len() || !ascii_word(bytes[m.end()]))
    });
    matched
}

/// `roll` aporta un valor 0..99 por entrada cuando se necesita probabilidad.
/// `expand` resuelve macros del mismo contexto que el chat.
pub fn scan<'a>(
    entries: &'a [Entry],
    text: &str,
    expand: impl Fn(&str) -> String,
    roll: impl Fn(&str) -> u32,
) -> Vec<&'a Entry> {
    let text = expand(text);
    let mut hits = Vec::new();
    for entry in entries {
        if !entry.enabled {
            continue;
        }
        let matches =
            |key: &str| matches_key(&text, &expand(key), entry.case_sensitive, entry.whole_words);
        if !entry.constant {
            if !entry.keys.iter().any(|k| !k.is_empty() && matches(k)) {
                continue;
            }
            let secondaries: Vec<_> = entry
                .secondary_keys
                .iter()
                .filter(|k| !k.is_empty())
                .collect();
            if !secondaries.is_empty() {
                let count = secondaries.iter().filter(|k| matches(k)).count();
                let pass = match entry.selective_logic {
                    SelectiveLogic::AndAny => count > 0,
                    SelectiveLogic::AndAll => count == secondaries.len(),
                    SelectiveLogic::NotAny => count == 0,
                    SelectiveLogic::NotAll => count < secondaries.len(),
                };
                if !pass {
                    continue;
                }
            }
        }
        if entry.use_probability {
            if entry.probability == 0 {
                continue;
            }
            if entry.probability < 100 && roll(&entry.id) >= entry.probability {
                continue;
            }
        }
        hits.push(entry);
    }
    // Orden estable, igual al de la base.
    hits.sort_by_key(|e| e.order);
    hits
}

#[cfg(test)]
mod tests {
    use super::*;

    fn entry() -> Entry {
        Entry {
            id: "e".into(),
            enabled: true,
            constant: false,
            keys: vec!["Al".into()],
            secondary_keys: vec![],
            selective_logic: SelectiveLogic::AndAny,
            case_sensitive: false,
            whole_words: true,
            use_probability: false,
            probability: 100,
            order: 1,
            content: "Dato".into(),
        }
    }

    #[test]
    fn avoids_substring_false_positives() {
        let entries = [entry()];
        assert!(scan(&entries, "always", str::to_owned, |_| 0).is_empty());
        assert_eq!(scan(&entries, "Hola Al.", str::to_owned, |_| 0).len(), 1);
    }

    #[test]
    fn respects_secondary_and_probability() {
        let mut e = entry();
        e.secondary_keys = vec!["puerta".into(), "luz".into()];
        e.selective_logic = SelectiveLogic::AndAll;
        e.use_probability = true;
        e.probability = 40;
        let entries = [e];
        assert!(scan(&entries, "Al puerta", str::to_owned, |_| 0).is_empty());
        assert!(scan(&entries, "Al puerta luz", str::to_owned, |_| 40).is_empty());
        assert_eq!(
            scan(&entries, "Al puerta luz", str::to_owned, |_| 39).len(),
            1
        );
    }

    #[test]
    fn constants_still_obey_probability_and_enablement() {
        let mut e = entry();
        e.constant = true;
        e.use_probability = true;
        e.probability = 0;
        assert!(scan(&[e.clone()], "", str::to_owned, |_| 0).is_empty());
        e.probability = 100;
        e.enabled = false;
        assert!(scan(&[e], "", str::to_owned, |_| 0).is_empty());
    }
}
