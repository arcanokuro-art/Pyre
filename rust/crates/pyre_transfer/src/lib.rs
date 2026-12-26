//! Intercambio de perfiles y recursos. Los archivos se validan en memoria
//! antes de que el llamador decida escribirlos en su almacenamiento privado.
use pyre_domain::{DomainError, Profile};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::{BTreeMap, BTreeSet};
use std::io::{Cursor, Read, Write};
use zip::{write::SimpleFileOptions, ZipArchive, ZipWriter};

const VERSION: u32 = 1;

#[derive(Debug, Clone, Copy)]
pub struct Limits {
    pub archive_bytes: usize,
    pub expanded_bytes: usize,
    pub files: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Manifest {
    format_version: u32,
    profile_sha256: String,
    media: BTreeMap<String, String>,
}

#[derive(Debug, Clone)]
pub struct Media {
    pub mime: String,
    pub bytes: Vec<u8>,
}

#[derive(Debug, Clone)]
pub struct Bundle {
    pub profile: Profile,
    pub media: Vec<Media>,
}

fn invalid() -> DomainError {
    DomainError::new(
        "paquete_invalido",
        "El paquete es inválido o supera los límites permitidos.",
    )
}
fn digest(bytes: &[u8]) -> String {
    format!("{:x}", Sha256::digest(bytes))
}
fn valid_media(mime: &str, bytes: &[u8]) -> bool {
    match mime {
        "image/png" => bytes.starts_with(b"\x89PNG\r\n\x1a\n"),
        "image/jpeg" => bytes.starts_with(&[0xff, 0xd8, 0xff]),
        "image/webp" => bytes.len() >= 12 && &bytes[..4] == b"RIFF" && &bytes[8..12] == b"WEBP",
        _ => false,
    }
}

pub fn export_json(profile: &Profile) -> Result<Vec<u8>, DomainError> {
    profile.validate()?;
    serde_json::to_vec(profile).map_err(|_| invalid())
}

pub fn import_json(bytes: &[u8], limit: usize) -> Result<Profile, DomainError> {
    if bytes.len() > limit {
        return Err(invalid());
    }
    let profile: Profile = serde_json::from_slice(bytes).map_err(|_| invalid())?;
    profile.validate()?;
    Ok(profile)
}

pub fn export_bundle(bundle: &Bundle, limits: Limits) -> Result<Vec<u8>, DomainError> {
    let profile = export_json(&bundle.profile)?;
    let mut media = BTreeMap::new();
    let mut files = BTreeMap::new();
    for item in &bundle.media {
        if !valid_media(&item.mime, &item.bytes) {
            return Err(invalid());
        }
        let hash = digest(&item.bytes);
        media.insert(hash.clone(), item.mime.clone());
        files.insert(hash, &item.bytes);
    }
    let manifest = serde_json::to_vec(&Manifest {
        format_version: VERSION,
        profile_sha256: digest(&profile),
        media,
    })
    .map_err(|_| invalid())?;
    let expanded = files.values().try_fold(
        profile
            .len()
            .checked_add(manifest.len())
            .ok_or_else(invalid)?,
        |n, b| n.checked_add(b.len()).ok_or_else(invalid),
    )?;
    if files.len().checked_add(2).ok_or_else(invalid)? > limits.files
        || expanded > limits.expanded_bytes
    {
        return Err(invalid());
    }
    let mut zip = ZipWriter::new(Cursor::new(Vec::new()));
    let options = SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated);
    zip.start_file("manifest.json", options)
        .map_err(|_| invalid())?;
    zip.write_all(&manifest).map_err(|_| invalid())?;
    zip.start_file("profile.json", options)
        .map_err(|_| invalid())?;
    zip.write_all(&profile).map_err(|_| invalid())?;
    for (hash, bytes) in files {
        zip.start_file(format!("media/{hash}"), options)
            .map_err(|_| invalid())?;
        zip.write_all(bytes).map_err(|_| invalid())?;
    }
    let bytes = zip.finish().map_err(|_| invalid())?.into_inner();
    if bytes.len() > limits.archive_bytes {
        return Err(invalid());
    }
    Ok(bytes)
}

pub fn import_bundle(bytes: &[u8], limits: Limits) -> Result<Bundle, DomainError> {
    if bytes.len() > limits.archive_bytes {
        return Err(invalid());
    }
    let mut zip = ZipArchive::new(Cursor::new(bytes)).map_err(|_| invalid())?;
    if zip.len() > limits.files {
        return Err(invalid());
    }
    let mut files = BTreeMap::new();
    let mut names = BTreeSet::new();
    let mut remaining = limits.expanded_bytes;
    for index in 0..zip.len() {
        let mut file = zip.by_index(index).map_err(|_| invalid())?;
        let name = file.name().to_owned();
        let hash_name = name.strip_prefix("media/").is_some_and(|hash| {
            hash.len() == 64
                && hash
                    .bytes()
                    .all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase())
        });
        if !(name == "manifest.json" || name == "profile.json" || hash_name)
            || !names.insert(name.clone())
            || file.is_dir()
            || file
                .unix_mode()
                .is_some_and(|mode| mode & 0o170000 == 0o120000)
            || file.size() > remaining as u64
        {
            return Err(invalid());
        }
        let mut data = Vec::new();
        (&mut file)
            .take((remaining as u64).saturating_add(1))
            .read_to_end(&mut data)
            .map_err(|_| invalid())?;
        remaining = remaining.checked_sub(data.len()).ok_or_else(invalid)?;
        files.insert(name, data);
    }
    let manifest: Manifest =
        serde_json::from_slice(files.get("manifest.json").ok_or_else(invalid)?)
            .map_err(|_| invalid())?;
    if manifest.format_version != VERSION {
        return Err(invalid());
    }
    let profile_bytes = files.get("profile.json").ok_or_else(invalid)?;
    if digest(profile_bytes) != manifest.profile_sha256 || files.len() != manifest.media.len() + 2 {
        return Err(invalid());
    }
    let profile = import_json(profile_bytes, limits.expanded_bytes)?;
    let mut media = Vec::new();
    for (hash, mime) in manifest.media {
        let data = files.remove(&format!("media/{hash}")).ok_or_else(invalid)?;
        if digest(&data) != hash || !valid_media(&mime, &data) {
            return Err(invalid());
        }
        media.push(Media { mime, bytes: data });
    }
    Ok(Bundle { profile, media })
}

#[cfg(test)]
mod tests {
    use super::*;
    use pyre_domain::ProfileKind;
    use serde_json::json;

    fn limits() -> Limits {
        Limits {
            archive_bytes: 1_000_000,
            expanded_bytes: 1_000_000,
            files: 20,
        }
    }

    #[test]
    fn round_trips_all_profile_kinds() {
        for kind in [
            ProfileKind::CharHombre,
            ProfileKind::CharMujer,
            ProfileKind::UserHombre,
            ProfileKind::UserMujer,
        ] {
            let profile = Profile {
                id: "p".into(),
                kind,
                revision: 1,
                fields: json!({"campo": "valor"}),
            };
            let bundle = Bundle {
                profile: profile.clone(),
                media: vec![],
            };
            let bytes = export_bundle(&bundle, limits()).unwrap();
            assert_eq!(import_bundle(&bytes, limits()).unwrap().profile, profile);
            assert_eq!(
                import_json(&export_json(&profile).unwrap(), 10000).unwrap(),
                profile
            );
        }
    }

    #[test]
    fn rejects_paths_and_limits() {
        let mut zip = ZipWriter::new(Cursor::new(Vec::new()));
        zip.start_file("../escape", SimpleFileOptions::default())
            .unwrap();
        zip.write_all(b"no").unwrap();
        let bytes = zip.finish().unwrap().into_inner();
        assert!(import_bundle(&bytes, limits()).is_err());
        assert!(import_bundle(
            &bytes,
            Limits {
                archive_bytes: 1,
                ..limits()
            }
        )
        .is_err());
    }

    #[test]
    fn rejects_invalid_media() {
        let profile = Profile {
            id: "p".into(),
            kind: ProfileKind::CharHombre,
            revision: 1,
            fields: json!({}),
        };
        let bundle = Bundle {
            profile,
            media: vec![Media {
                mime: "image/png".into(),
                bytes: b"not png".to_vec(),
            }],
        };
        assert!(export_bundle(&bundle, limits()).is_err());
    }
}
