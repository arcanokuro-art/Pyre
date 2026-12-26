//! Adaptadores HTTP/SSE. Solo realizan solicitudes iniciadas por el llamador.
use futures_util::StreamExt;
use pyre_domain::DomainError;
use reqwest::{redirect::Policy, Client, Url};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::time::Duration;
use tokio::sync::watch;

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Provider {
    OpenAiCompatible,
    Anthropic,
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Role {
    System,
    User,
    Assistant,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Message {
    pub role: Role,
    pub content: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Request {
    pub provider: Provider,
    /// URL completa del endpoint de conversación.
    pub endpoint: String,
    pub model: String,
    pub messages: Vec<Message>,
    pub max_output_tokens: u32,
    pub timeout_seconds: u64,
    pub allow_local_http: bool,
}

#[derive(Debug, Clone)]
pub enum StreamEvent {
    Text(String),
    Usage(Value),
    Done,
}

fn error(code: &str, message: &str) -> DomainError {
    DomainError::new(code, message)
}

pub fn validate_endpoint(request: &Request) -> Result<Url, DomainError> {
    let url = Url::parse(&request.endpoint)
        .map_err(|_| error("url_invalida", "La dirección del proveedor no es válida."))?;
    let local = matches!(
        url.host_str(),
        Some("localhost" | "127.0.0.1" | "[::1]" | "::1")
    );
    if !url.username().is_empty()
        || url.password().is_some()
        || url.fragment().is_some()
        || !(url.scheme() == "https"
            || (request.allow_local_http && local && url.scheme() == "http"))
    {
        return Err(error(
            "url_insegura",
            "Usa HTTPS o habilita expresamente HTTP para un proveedor local.",
        ));
    }
    if request.model.trim().is_empty()
        || request.max_output_tokens == 0
        || request.timeout_seconds == 0
    {
        return Err(error(
            "configuracion",
            "El modelo, la reserva de salida y el tiempo de espera son obligatorios.",
        ));
    }
    Ok(url)
}

fn body(request: &Request) -> Value {
    let messages: Vec<_> = request
        .messages
        .iter()
        .filter_map(|m| {
            let role = match m.role {
                Role::System if matches!(request.provider, Provider::Anthropic) => return None,
                Role::System => "system",
                Role::User => "user",
                Role::Assistant => "assistant",
            };
            Some(json!({"role": role, "content": m.content}))
        })
        .collect();
    match request.provider {
        Provider::OpenAiCompatible => json!({
            "model": request.model, "messages": messages, "stream": true,
            "max_tokens": request.max_output_tokens
        }),
        Provider::Anthropic => {
            let system = request
                .messages
                .iter()
                .filter(|m| matches!(m.role, Role::System))
                .map(|m| m.content.as_str())
                .collect::<Vec<_>>()
                .join("\n\n");
            json!({"model": request.model, "system": system, "messages": messages,
                "stream": true, "max_tokens": request.max_output_tokens})
        }
    }
}

pub fn status_error(status: u16) -> DomainError {
    match status {
        401 | 403 => error("autenticacion", "El proveedor rechazó las credenciales."),
        429 => error(
            "limite_api",
            "El proveedor alcanzó su límite de solicitudes.",
        ),
        500..=599 => error("proveedor", "El proveedor informó un error temporal."),
        _ => error("respuesta_api", "El proveedor rechazó la solicitud."),
    }
}

const MAX_FRAME: usize = 1 << 20;

#[derive(Default)]
pub struct SseDecoder {
    pending: Vec<u8>,
    data: Vec<String>,
    data_size: usize,
}

impl SseDecoder {
    pub fn feed(&mut self, chunk: &[u8]) -> Result<Vec<String>, DomainError> {
        self.pending.extend_from_slice(chunk);
        let mut frames = Vec::new();
        while let Some(end) = self.pending.iter().position(|b| *b == b'\n') {
            if end > MAX_FRAME {
                return Err(error(
                    "evento_grande",
                    "El evento de la API supera el límite.",
                ));
            }
            let line: Vec<_> = self.pending.drain(..=end).collect();
            let line = std::str::from_utf8(&line)
                .map_err(|_| error("respuesta_api", "La API envió texto inválido."))?
                .trim_end_matches(['\r', '\n']);
            if line.is_empty() {
                if !self.data.is_empty() {
                    frames.push(self.data.join("\n"));
                    self.data.clear();
                    self.data_size = 0;
                }
            } else if let Some(value) = line.strip_prefix("data:") {
                let value = value.strip_prefix(' ').unwrap_or(value);
                self.data_size = self.data_size.saturating_add(value.len().saturating_add(1));
                if self.data_size > MAX_FRAME {
                    return Err(error(
                        "evento_grande",
                        "El evento de la API supera el límite.",
                    ));
                }
                self.data.push(value.into());
            }
        }
        if self.pending.len() > MAX_FRAME {
            return Err(error(
                "evento_grande",
                "El evento de la API supera el límite.",
            ));
        }
        Ok(frames)
    }
}

fn decode(provider: Provider, frame: &str) -> Result<Vec<StreamEvent>, DomainError> {
    if frame.trim() == "[DONE]" {
        return Ok(vec![StreamEvent::Done]);
    }
    let value: Value = serde_json::from_str(frame)
        .map_err(|_| error("respuesta_api", "La API envió un evento JSON inválido."))?;
    if value.get("error").is_some() || value["type"] == "error" {
        return Err(error("proveedor", "El proveedor interrumpió la respuesta."));
    }
    let mut events = Vec::new();
    match provider {
        Provider::OpenAiCompatible => {
            if let Some(choices) = value["choices"].as_array() {
                for choice in choices {
                    if let Some(text) = choice["delta"]["content"].as_str() {
                        events.push(StreamEvent::Text(text.into()));
                    }
                }
            }
            if let Some(usage) = value.get("usage").filter(|v| !v.is_null()) {
                events.push(StreamEvent::Usage(usage.clone()));
            }
        }
        Provider::Anthropic => {
            if let Some(text) = value["delta"]["text"].as_str() {
                events.push(StreamEvent::Text(text.into()));
            }
            if let Some(usage) = value.get("usage") {
                events.push(StreamEvent::Usage(usage.clone()));
            }
            if value["type"] == "message_stop" {
                events.push(StreamEvent::Done);
            }
        }
    }
    Ok(events)
}

async fn cancelled(signal: &mut watch::Receiver<bool>) {
    loop {
        if *signal.borrow() {
            return;
        }
        if signal.changed().await.is_err() {
            return;
        }
    }
}

pub async fn stream(
    request: &Request,
    key: &str,
    mut cancel: watch::Receiver<bool>,
    mut emit: impl FnMut(StreamEvent),
) -> Result<(), DomainError> {
    let url = validate_endpoint(request)?;
    if key.trim().is_empty()
        && !(request.allow_local_http
            && matches!(
                url.host_str(),
                Some("localhost" | "127.0.0.1" | "[::1]" | "::1")
            ))
    {
        return Err(error("credenciales", "Falta la credencial del proveedor."));
    }
    let client = Client::builder()
        .redirect(Policy::none())
        .timeout(Duration::from_secs(request.timeout_seconds))
        .build()
        .map_err(|_| error("red", "No se pudo preparar la conexión."))?;
    let builder = client.post(url).json(&body(request));
    let builder = if key.trim().is_empty() {
        builder
    } else {
        match request.provider {
            Provider::OpenAiCompatible => builder.bearer_auth(key),
            Provider::Anthropic => builder
                .header("x-api-key", key)
                .header("anthropic-version", "2023-06-01"),
        }
    };
    let builder = if matches!(request.provider, Provider::Anthropic) && key.trim().is_empty() {
        builder.header("anthropic-version", "2023-06-01")
    } else {
        builder
    };
    let response = tokio::select! {
        _ = cancelled(&mut cancel) => return Err(error("cancelado", "Generación cancelada.")),
        result = builder.send() => result.map_err(|_| error("red", "No se pudo conectar con el proveedor."))?,
    };
    if !response.status().is_success() {
        return Err(status_error(response.status().as_u16()));
    }
    let mut stream = response.bytes_stream();
    let mut decoder = SseDecoder::default();
    loop {
        let chunk = tokio::select! {
            _ = cancelled(&mut cancel) => return Err(error("cancelado", "Generación cancelada.")),
            chunk = stream.next() => chunk,
        };
        let Some(chunk) = chunk else {
            return Err(error(
                "conexion_interrumpida",
                "La conexión terminó antes de confirmar la respuesta.",
            ));
        };
        let chunk =
            chunk.map_err(|_| error("conexion_interrumpida", "La conexión se interrumpió."))?;
        for frame in decoder.feed(&chunk)? {
            for event in decode(request.provider, &frame)? {
                let done = matches!(event, StreamEvent::Done);
                emit(event);
                if done {
                    return Ok(());
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    pub(super) fn request() -> Request {
        Request {
            provider: Provider::OpenAiCompatible,
            endpoint: "https://example.org/v1/chat/completions".into(),
            model: "modelo".into(),
            messages: vec![Message {
                role: Role::User,
                content: "Hola".into(),
            }],
            max_output_tokens: 10,
            timeout_seconds: 5,
            allow_local_http: false,
        }
    }

    #[test]
    fn endpoint_requires_tls_or_explicit_local_exception() {
        let mut r = request();
        assert!(validate_endpoint(&r).is_ok());
        r.endpoint = "http://localhost:8080/chat".into();
        assert!(validate_endpoint(&r).is_err());
        r.allow_local_http = true;
        assert!(validate_endpoint(&r).is_ok());
        r.endpoint = "https://usuario:clave@example.org/chat".into();
        assert!(validate_endpoint(&r).is_err());
        r.endpoint = "http://example.org/chat".into();
        assert!(validate_endpoint(&r).is_err());
    }

    #[test]
    fn handles_split_utf8_and_multiline_frames() {
        let mut decoder = SseDecoder::default();
        let data = "data: Hola 🌙\r\ndata: mundo\r\n\r\n".as_bytes();
        let split = data.iter().position(|b| *b == 0xf0).unwrap() + 2;
        assert!(decoder.feed(&data[..split]).unwrap().is_empty());
        assert_eq!(decoder.feed(&data[split..]).unwrap(), ["Hola 🌙\nmundo"]);
    }

    #[test]
    fn decodes_provider_deltas_and_errors() {
        let events = decode(
            Provider::OpenAiCompatible,
            r#"{"choices":[{"delta":{"content":"Hola"}}]}"#,
        )
        .unwrap();
        assert!(matches!(&events[0], StreamEvent::Text(t) if t == "Hola"));
        assert!(decode(Provider::Anthropic, r#"{"type":"error"}"#).is_err());
        assert_eq!(status_error(429).code, "limite_api");
    }

    #[test]
    fn anthropic_separates_system_messages() {
        let mut r = request();
        r.provider = Provider::Anthropic;
        r.messages.insert(
            0,
            Message {
                role: Role::System,
                content: "Reglas".into(),
            },
        );
        let b = body(&r);
        assert_eq!(b["system"], "Reglas");
        assert_eq!(b["messages"].as_array().unwrap().len(), 1);
    }

    #[tokio::test]
    async fn streams_from_local_test_endpoint() {
        use tokio::io::{AsyncReadExt, AsyncWriteExt};
        use tokio::net::TcpListener;
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let address = listener.local_addr().unwrap();
        let server = tokio::spawn(async move {
            let (mut socket, _) = listener.accept().await.unwrap();
            let mut buf = [0u8; 8192];
            let _ = socket.read(&mut buf).await.unwrap();
            let body = concat!(
                r#"data: {"choices":[{"delta":{"content":"Hola"}}]}"#,
                "\n\ndata: [DONE]\n\n"
            );
            let header = format!("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nContent-Length: {}\r\nConnection: close\r\n\r\n", body.len());
            socket.write_all(header.as_bytes()).await.unwrap();
            socket.write_all(body.as_bytes()).await.unwrap();
        });
        let mut r = request();
        r.endpoint = format!("http://{address}/chat");
        r.allow_local_http = true;
        let (_sender, receiver) = watch::channel(false);
        let mut text = String::new();
        stream(&r, "", receiver, |event| {
            if let StreamEvent::Text(part) = event {
                text.push_str(&part);
            }
        })
        .await
        .unwrap();
        server.await.unwrap();
        assert_eq!(text, "Hola");
    }

    #[tokio::test]
    async fn cancels_before_request() {
        let (sender, receiver) = watch::channel(true);
        let result = stream(&request(), "prueba", receiver, |_| {}).await;
        drop(sender);
        assert_eq!(result.unwrap_err().code, "cancelado");
    }
}

/// Trabajos iniciados explícitamente por la interfaz. El estado y las claves
/// viven solo en memoria. Liberar un trabajo solicita su cancelación.
pub mod jobs {
    use super::{stream, DomainError, Request, StreamEvent};
    use serde::Serialize;
    use serde_json::Value;
    use std::collections::BTreeMap;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::sync::{Arc, Mutex, OnceLock};
    use tokio::sync::watch;

    const MAX_JOBS: usize = 8;
    const MAX_EVENTS: usize = 4096;
    const MAX_BYTES: usize = 2 * 1024 * 1024;

    #[derive(Debug, Clone, Serialize)]
    #[serde(tag = "type", content = "data", rename_all = "snake_case")]
    pub enum Output {
        Text(String),
        Usage(Value),
        Done,
        Error(DomainError),
    }

    struct Job {
        events: Vec<Output>,
        bytes: usize,
        finished: bool,
        cancel: watch::Sender<bool>,
    }

    static ACTIVE: AtomicUsize = AtomicUsize::new(0);
    struct ActiveGuard;
    impl Drop for ActiveGuard {
        fn drop(&mut self) {
            ACTIVE.fetch_sub(1, Ordering::SeqCst);
        }
    }

    type Registry = Mutex<BTreeMap<String, Arc<Mutex<Job>>>>;
    fn registry() -> &'static Registry {
        static REGISTRY: OnceLock<Registry> = OnceLock::new();
        REGISTRY.get_or_init(|| Mutex::new(BTreeMap::new()))
    }

    fn invalid() -> DomainError {
        DomainError::new(
            "trabajo_invalido",
            "La solicitud no está disponible o supera los límites.",
        )
    }

    #[derive(Serialize)]
    pub struct Page {
        pub events: Vec<Output>,
        pub next: usize,
        pub finished: bool,
    }

    pub fn start(id: String, request: Request, key: String) -> Result<(), DomainError> {
        super::validate_endpoint(&request)?;
        if id.trim().is_empty() || id.len() > 128 {
            return Err(invalid());
        }
        let (cancel, receiver) = watch::channel(false);
        let job = Arc::new(Mutex::new(Job {
            events: Vec::new(),
            bytes: 0,
            finished: false,
            cancel,
        }));
        let mut jobs = registry().lock().map_err(|_| invalid())?;
        if jobs.len() >= MAX_JOBS
            || jobs.contains_key(&id)
            || ACTIVE.load(Ordering::SeqCst) >= MAX_JOBS
        {
            return Err(invalid());
        }
        ACTIVE.fetch_add(1, Ordering::SeqCst);
        jobs.insert(id.clone(), job.clone());
        let result = std::thread::Builder::new()
            .name("pyre-api".into())
            .spawn(move || {
                let _guard = ActiveGuard;
                let result = match tokio::runtime::Builder::new_current_thread()
                    .enable_all()
                    .build()
                {
                    Ok(runtime) => runtime.block_on(stream(&request, &key, receiver, |event| {
                        if let Ok(mut state) = job.lock() {
                            let output = match event {
                                StreamEvent::Text(s) => Output::Text(s),
                                StreamEvent::Usage(v) => Output::Usage(v),
                                StreamEvent::Done => Output::Done,
                            };
                            let size = match &output {
                                Output::Text(s) => s.len(),
                                Output::Usage(v) => v.to_string().len(),
                                _ => 0,
                            };
                            if state.events.len() >= MAX_EVENTS
                                || state.bytes.saturating_add(size) > MAX_BYTES
                            {
                                let _ = state.cancel.send(true);
                            } else {
                                state.bytes += size;
                                state.events.push(output);
                            }
                        }
                    })),
                    Err(_) => Err(DomainError::new(
                        "nucleo",
                        "No se pudo iniciar la conexión.",
                    )),
                };
                if let Ok(mut state) = job.lock() {
                    if let Err(error) = result {
                        state.events.push(Output::Error(error));
                    }
                    state.finished = true;
                }
            });
        if result.is_err() {
            ACTIVE.fetch_sub(1, Ordering::SeqCst);
            jobs.remove(&id);
            return Err(invalid());
        }
        Ok(())
    }

    pub fn poll(id: &str, cursor: usize) -> Result<Page, DomainError> {
        let jobs = registry().lock().map_err(|_| invalid())?;
        let job = jobs
            .get(id)
            .ok_or_else(invalid)?
            .lock()
            .map_err(|_| invalid())?;
        if cursor > job.events.len() {
            return Err(invalid());
        }
        Ok(Page {
            events: job.events[cursor..].to_vec(),
            next: job.events.len(),
            finished: job.finished,
        })
    }

    pub fn cancel(id: &str) -> Result<(), DomainError> {
        let jobs = registry().lock().map_err(|_| invalid())?;
        let job = jobs
            .get(id)
            .ok_or_else(invalid)?
            .lock()
            .map_err(|_| invalid())?;
        let _ = job.cancel.send(true);
        Ok(())
    }

    pub fn release(id: &str) -> Result<(), DomainError> {
        let mut jobs = registry().lock().map_err(|_| invalid())?;
        let job = jobs.remove(id).ok_or_else(invalid)?;
        let job = job.lock().map_err(|_| invalid())?;
        let _ = job.cancel.send(true);
        Ok(())
    }
}

#[cfg(test)]
mod job_tests {
    use super::{jobs, tests::request};
    use std::io::{Read, Write};
    use std::net::TcpListener;
    use std::time::{Duration, Instant};

    #[test]
    fn job_stream_can_be_polled_and_released() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let address = listener.local_addr().unwrap();
        let server = std::thread::spawn(move || {
            let (mut socket, _) = listener.accept().unwrap();
            let mut buffer = [0u8; 8192];
            let _ = socket.read(&mut buffer).unwrap();
            let body =
                "data: {\"choices\":[{\"delta\":{\"content\":\"Hola\"}}]}\n\ndata: [DONE]\n\n";
            write!(socket, "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}", body.len(), body).unwrap();
        });
        let mut request = request();
        request.endpoint = format!("http://{address}/chat");
        request.allow_local_http = true;
        let id = "prueba-trabajo".to_owned();
        jobs::start(id.clone(), request, String::new()).unwrap();
        let deadline = Instant::now() + Duration::from_secs(10);
        loop {
            let page = jobs::poll(&id, 0).unwrap();
            if page.finished {
                let value = serde_json::to_value(page).unwrap();
                assert_eq!(value["events"][0]["data"], "Hola");
                assert_eq!(value["events"][1]["type"], "done");
                break;
            }
            assert!(Instant::now() < deadline);
            std::thread::sleep(Duration::from_millis(10));
        }
        assert!(jobs::poll(&id, 999).is_err());
        jobs::release(&id).unwrap();
        assert!(jobs::poll(&id, 0).is_err());
        server.join().unwrap();
    }
}
