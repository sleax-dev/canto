pub mod eq;

use std::collections::VecDeque;
use std::fs::File;
use std::io::Cursor;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, Ordering};
use std::sync::{mpsc, Arc, Mutex};
use std::thread;
use std::time::Duration;

use anyhow::Result;
use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use symphonia::core::audio::SampleBuffer;
use symphonia::core::codecs::{DecoderOptions, CODEC_TYPE_NULL};
use symphonia::core::errors::Error as SymphoniaError;
use symphonia::core::formats::{FormatOptions, SeekMode, SeekTo};
use symphonia::core::io::MediaSourceStream;
use symphonia::core::meta::MetadataOptions;
use symphonia::core::probe::Hint;
use symphonia::core::units::Time;

use crate::eq::TenBandEq;

enum AudioCmd {
    LoadAndPlay(PathBuf),
    LoadAndPlayBytes(Vec<u8>, String),
    SeekMs(u64),
    Stop,
    SetEqEnabled(bool),
    SetEqGains([f32; 10]),
}

/// What the interface and the decoder thread share
struct Shared {
    is_playing: Arc<AtomicBool>,
    position_ms: AtomicU64,
    duration_ms: AtomicU64,
    volume_bits: Arc<AtomicU32>,
    track_finished: AtomicBool,
    failed: AtomicBool,
}

/// Plays local files (FLAC, ALAC, WAV, MP3, AAC, Ogg, Opus) through the system's audio output,
/// with a 10 band equalizer. Decoding runs on its own thread.
pub struct LocalAudioEngine {
    cmd_tx: mpsc::Sender<AudioCmd>,
    shared: Arc<Shared>,
}

impl LocalAudioEngine {
    pub fn new() -> Self {
        let (cmd_tx, cmd_rx) = mpsc::channel::<AudioCmd>();
        let shared = Arc::new(Shared {
            is_playing: Arc::new(AtomicBool::new(false)),
            position_ms: AtomicU64::new(0),
            duration_ms: AtomicU64::new(0),
            volume_bits: Arc::new(AtomicU32::new(0.85_f32.to_bits())),
            track_finished: AtomicBool::new(false),
            failed: AtomicBool::new(false),
        });
        let worker = Arc::clone(&shared);
        thread::Builder::new()
            .name("canto-audio-decoder".into())
            .spawn(move || decoder_worker(cmd_rx, &worker))
            .expect("spawn audio decoder thread");
        Self { cmd_tx, shared }
    }

    /// True once after a file or output device could not be opened
    pub fn take_error(&self) -> bool {
        self.shared.failed.swap(false, Ordering::SeqCst)
    }

    pub fn play_file(&self, path: PathBuf) {
        self.shared.track_finished.store(false, Ordering::SeqCst);
        self.shared.is_playing.store(true, Ordering::SeqCst);
        let _ = self.cmd_tx.send(AudioCmd::LoadAndPlay(path));
    }

    pub fn play_bytes(&self, bytes: Vec<u8>, ext: String) {
        self.shared.track_finished.store(false, Ordering::SeqCst);
        self.shared.is_playing.store(true, Ordering::SeqCst);
        let _ = self.cmd_tx.send(AudioCmd::LoadAndPlayBytes(bytes, ext));
    }

    pub fn set_playing(&self, playing: bool) {
        self.shared.is_playing.store(playing, Ordering::SeqCst);
    }

    pub fn is_playing(&self) -> bool {
        self.shared.is_playing.load(Ordering::Relaxed)
    }

    pub fn stop(&self) {
        self.shared.is_playing.store(false, Ordering::SeqCst);
        self.shared.position_ms.store(0, Ordering::SeqCst);
        let _ = self.cmd_tx.send(AudioCmd::Stop);
    }

    pub fn seek_ms(&self, ms: u64) {
        self.shared.position_ms.store(ms, Ordering::SeqCst);
        let _ = self.cmd_tx.send(AudioCmd::SeekMs(ms));
    }

    pub fn set_volume(&self, v: f32) {
        self.shared.volume_bits.store(v.clamp(0.0, 1.0).to_bits(), Ordering::Relaxed);
    }

    pub fn set_eq_enabled(&self, enabled: bool) {
        let _ = self.cmd_tx.send(AudioCmd::SetEqEnabled(enabled));
    }

    pub fn set_eq_gains(&self, gains: [f32; 10]) {
        let _ = self.cmd_tx.send(AudioCmd::SetEqGains(gains));
    }

    pub fn position_ms(&self) -> u64 {
        self.shared.position_ms.load(Ordering::Relaxed)
    }

    pub fn duration_ms(&self) -> u64 {
        self.shared.duration_ms.load(Ordering::Relaxed)
    }

    pub fn take_track_finished(&self) -> bool {
        self.shared.track_finished.swap(false, Ordering::SeqCst)
    }
}

impl Default for LocalAudioEngine {
    fn default() -> Self {
        Self::new()
    }
}

struct SharedRing {
    samples: VecDeque<f32>,
    eq: TenBandEq,
    sample_rate: u32,
}

fn decoder_worker(cmd_rx: mpsc::Receiver<AudioCmd>, shared: &Shared) {
    let ring = Arc::new(Mutex::new(SharedRing {
        samples: VecDeque::with_capacity(48_000 * 4),
        eq: TenBandEq::new(48_000.0),
        sample_rate: 48_000,
    }));

    let mut current_stream: Option<cpal::Stream> = None;
    let mut current_out_sr: u32 = 0;

    let mut active_format: Option<Box<dyn symphonia::core::formats::FormatReader>> = None;
    let mut active_decoder: Option<Box<dyn symphonia::core::codecs::Decoder>> = None;
    let mut active_track_id: u32 = 0;
    let mut active_channels: usize = 2;
    let mut active_src_sr: u32 = 48_000;
    let mut active_timebase_num: u64 = 1;
    let mut active_timebase_den: u64 = 48_000;
    let mut eof_reached = false;

    loop {
        while let Ok(cmd) = cmd_rx.try_recv() {
            match cmd {
                AudioCmd::SetEqEnabled(en) => {
                    if let Ok(mut r) = ring.lock() {
                        r.eq.set_enabled(en);
                    }
                }
                AudioCmd::SetEqGains(g) => {
                    if let Ok(mut r) = ring.lock() {
                        r.eq.set_gains(g);
                    }
                }
                AudioCmd::Stop => {
                    active_format = None;
                    active_decoder = None;
                    eof_reached = false;
                    if let Ok(mut r) = ring.lock() {
                        r.samples.clear();
                    }
                }
                AudioCmd::SeekMs(ms) => {
                    if let Some(fmt) = active_format.as_mut() {
                        let secs = ms / 1000;
                        let frac = (ms % 1000) as f64 / 1000.0;
                        let _ = fmt.seek(
                            SeekMode::Accurate,
                            SeekTo::Time { time: Time::new(secs, frac), track_id: Some(active_track_id) },
                        );
                        if let Some(dec) = active_decoder.as_mut() {
                            dec.reset();
                        }
                        if let Ok(mut r) = ring.lock() {
                            r.samples.clear();
                        }
                        eof_reached = false;
                    }
                }
                AudioCmd::LoadAndPlay(path) => {
                    active_format = None;
                    active_decoder = None;
                    eof_reached = false;
                    if let Ok(mut r) = ring.lock() {
                        r.samples.clear();
                    }
                    let opened = File::open(&path).map_err(anyhow::Error::from).and_then(|file| {
                        let ext = path.extension().and_then(|e| e.to_str()).unwrap_or("");
                        open_symphonia_source(MediaSourceStream::new(Box::new(file), Default::default()), ext)
                    });
                    match opened {
                        Ok((fmt, dec, track_id, src_sr, channels, dur_ms, tb_num, tb_den)) => {
                            active_format = Some(fmt);
                            active_decoder = Some(dec);
                            active_track_id = track_id;
                            active_src_sr = src_sr;
                            active_channels = channels.max(1);
                            active_timebase_num = tb_num;
                            active_timebase_den = tb_den.max(1);
                            shared.duration_ms.store(dur_ms, Ordering::SeqCst);
                            shared.position_ms.store(0, Ordering::SeqCst);

                            if current_stream.is_none() || current_out_sr != src_sr {
                                drop(current_stream.take());
                                current_out_sr = 0;
                                match open_output_stream(
                                    src_sr,
                                    Arc::clone(&ring),
                                    Arc::clone(&shared.is_playing),
                                    Arc::clone(&shared.volume_bits),
                                ) {
                                    Ok((stream, actual_sr)) => {
                                        current_out_sr = actual_sr;
                                        if let Ok(mut r) = ring.lock() {
                                            r.sample_rate = actual_sr;
                                            r.eq.set_sample_rate(actual_sr as f32);
                                        }
                                        let _ = stream.play();
                                        current_stream = Some(stream);
                                    }
                                    Err(e) => {
                                        shared.failed.store(true, Ordering::SeqCst);
                                        shared.is_playing.store(false, Ordering::SeqCst);
                                        tracing::error!("CPAL open output failed: {e}");
                                    }
                                }
                            }
                        }
                        Err(e) => {
                            tracing::error!("Failed to open audio file {:?}: {e}", path);
                            shared.failed.store(true, Ordering::SeqCst);
                            shared.is_playing.store(false, Ordering::SeqCst);
                        }
                    }
                }
                AudioCmd::LoadAndPlayBytes(bytes, ext) => {
                    active_format = None;
                    active_decoder = None;
                    eof_reached = false;
                    if let Ok(mut r) = ring.lock() {
                        r.samples.clear();
                    }
                    let mss = MediaSourceStream::new(Box::new(Cursor::new(bytes)), Default::default());
                    match open_symphonia_source(mss, &ext) {
                        Ok((fmt, dec, track_id, src_sr, channels, dur_ms, tb_num, tb_den)) => {
                            active_format = Some(fmt);
                            active_decoder = Some(dec);
                            active_track_id = track_id;
                            active_src_sr = src_sr;
                            active_channels = channels.max(1);
                            active_timebase_num = tb_num;
                            active_timebase_den = tb_den.max(1);
                            shared.duration_ms.store(dur_ms, Ordering::SeqCst);
                            shared.position_ms.store(0, Ordering::SeqCst);

                            if current_stream.is_none() || current_out_sr != src_sr {
                                drop(current_stream.take());
                                if let Ok((stream, actual_sr)) = open_output_stream(
                                    src_sr,
                                    Arc::clone(&ring),
                                    Arc::clone(&shared.is_playing),
                                    Arc::clone(&shared.volume_bits),
                                ) {
                                    current_out_sr = actual_sr;
                                    if let Ok(mut r) = ring.lock() {
                                        r.sample_rate = actual_sr;
                                        r.eq.set_sample_rate(actual_sr as f32);
                                    }
                                    let _ = stream.play();
                                    current_stream = Some(stream);
                                }
                            }
                        }
                        Err(e) => {
                            tracing::error!("Failed to open audio stream bytes: {e}");
                            shared.failed.store(true, Ordering::SeqCst);
                            shared.is_playing.store(false, Ordering::SeqCst);
                        }
                    }
                }
            }
        }

        // Keep ring buffer fed with ~0.5s of decoded stereo f32 PCM
        let ring_len = ring.lock().map(|r| r.samples.len()).unwrap_or(0);
        let max_buf = (current_out_sr.max(48_000) as usize) * 2;
        if let (Some(fmt), Some(dec)) = (active_format.as_mut(), active_decoder.as_mut()) {
            if !eof_reached && ring_len < max_buf {
                match fmt.next_packet() {
                    Ok(packet) => {
                        if packet.track_id() != active_track_id {
                            continue;
                        }
                        let ts_ms =
                            (packet.ts() as u128 * active_timebase_num as u128 * 1000) / (active_timebase_den as u128);
                        // Report what is audible, not what was just decoded into the buffer
                        let buffered_ms = (ring_len as u64 / 2) * 1000 / current_out_sr.max(1) as u64;
                        shared.position_ms.store((ts_ms as u64).saturating_sub(buffered_ms), Ordering::Relaxed);

                        match dec.decode(&packet) {
                            Ok(decoded) => {
                                let spec = *decoded.spec();
                                let mut sample_buf = SampleBuffer::<f32>::new(decoded.capacity() as u64, spec);
                                sample_buf.copy_interleaved_ref(decoded);
                                let samples = sample_buf.samples();
                                let ch = spec.channels.count().max(1);
                                let out_sr = if current_out_sr > 0 { current_out_sr } else { active_src_sr };
                                let stereo = to_stereo_resampled(
                                    samples,
                                    ch.max(active_channels.min(ch)),
                                    active_src_sr,
                                    out_sr,
                                );
                                if let Ok(mut r) = ring.lock() {
                                    r.samples.extend(stereo);
                                }
                            }
                            Err(SymphoniaError::DecodeError(_)) => continue,
                            Err(_) => {
                                eof_reached = true;
                            }
                        }
                    }
                    Err(SymphoniaError::IoError(err)) if err.kind() == std::io::ErrorKind::UnexpectedEof => {
                        eof_reached = true;
                    }
                    Err(_) => {
                        eof_reached = true;
                    }
                }
            } else if eof_reached && ring_len == 0 {
                active_format = None;
                active_decoder = None;
                eof_reached = false;
                shared.is_playing.store(false, Ordering::SeqCst);
                shared.track_finished.store(true, Ordering::SeqCst);
            } else {
                thread::sleep(Duration::from_millis(8));
            }
        } else {
            thread::sleep(Duration::from_millis(16));
        }
    }
}

fn to_stereo_resampled(samples: &[f32], ch: usize, src_sr: u32, dst_sr: u32) -> Vec<f32> {
    let frames = samples.len() / ch;
    let mut stereo = Vec::with_capacity(frames * 2);
    for f in 0..frames {
        let l = samples[f * ch];
        let r = if ch >= 2 { samples[f * ch + 1] } else { l };
        stereo.push(l);
        stereo.push(r);
    }
    if src_sr == dst_sr || frames == 0 {
        return stereo;
    }
    let ratio = src_sr as f64 / dst_sr as f64;
    let out_frames = ((frames as f64) / ratio).round() as usize;
    let mut out = Vec::with_capacity(out_frames * 2);
    for i in 0..out_frames {
        let pos = i as f64 * ratio;
        let idx = (pos.floor() as usize).min(frames - 1);
        let next = (idx + 1).min(frames - 1);
        let frac = (pos - idx as f64) as f32;
        let l = stereo[idx * 2] * (1.0 - frac) + stereo[next * 2] * frac;
        let r = stereo[idx * 2 + 1] * (1.0 - frac) + stereo[next * 2 + 1] * frac;
        out.push(l);
        out.push(r);
    }
    out
}

#[allow(clippy::type_complexity)]
fn open_symphonia_source(
    mss: MediaSourceStream,
    ext: &str,
) -> Result<(
    Box<dyn symphonia::core::formats::FormatReader>,
    Box<dyn symphonia::core::codecs::Decoder>,
    u32,
    u32,
    usize,
    u64,
    u64,
    u64,
)> {
    let mut hint = Hint::new();
    if !ext.is_empty() {
        hint.with_extension(ext);
    }
    let probed =
        symphonia::default::get_probe().format(&hint, mss, &FormatOptions::default(), &MetadataOptions::default())?;
    let format = probed.format;
    let track = format
        .tracks()
        .iter()
        .find(|t| t.codec_params.codec != CODEC_TYPE_NULL)
        .ok_or_else(|| anyhow::anyhow!("No supported audio track found"))?;

    let track_id = track.id;
    let sr = track.codec_params.sample_rate.unwrap_or(48_000);
    let ch = track.codec_params.channels.map(|c| c.count()).unwrap_or(2);
    let tb = track.codec_params.time_base.unwrap_or_else(|| symphonia::core::units::TimeBase::new(1, sr));
    let dur_ms = track
        .codec_params
        .n_frames
        .map(|n| (n as u128 * tb.numer as u128 * 1000 / tb.denom.max(1) as u128) as u64)
        .unwrap_or(0);

    let decoder = symphonia::default::get_codecs().make(&track.codec_params, &DecoderOptions::default())?;
    Ok((format, decoder, track_id, sr, ch, dur_ms, tb.numer as u64, tb.denom as u64))
}

fn open_output_stream(
    preferred_sr: u32,
    ring: Arc<Mutex<SharedRing>>,
    is_playing: Arc<AtomicBool>,
    volume_bits: Arc<AtomicU32>,
) -> Result<(cpal::Stream, u32)> {
    let host = cpal::default_host();
    let device = host.default_output_device().ok_or_else(|| anyhow::anyhow!("No default audio output device"))?;

    let mut chosen_sr = preferred_sr;
    let mut chosen_config = None;
    if let Ok(ranges) = device.supported_output_configs() {
        for r in ranges {
            if r.channels() >= 2
                && r.sample_format() == cpal::SampleFormat::F32
                && r.min_sample_rate().0 <= preferred_sr
                && r.max_sample_rate().0 >= preferred_sr
            {
                chosen_config = Some(r.with_sample_rate(cpal::SampleRate(preferred_sr)).config());
                break;
            }
        }
    }
    let config = match chosen_config {
        Some(c) => c,
        None => {
            let def = device.default_output_config()?;
            chosen_sr = def.sample_rate().0;
            def.config()
        }
    };

    let channels = config.channels as usize;
    // The volume glides to its new value within about 15 ms; a jump would crackle
    let glide = 1.0 - (-1.0 / (0.005 * chosen_sr as f32)).exp();
    let mut vol = f32::from_bits(volume_bits.load(Ordering::Relaxed));
    let stream = device.build_output_stream(
        &config,
        move |data: &mut [f32], _: &cpal::OutputCallbackInfo| {
            let playing = is_playing.load(Ordering::Relaxed);
            let target = f32::from_bits(volume_bits.load(Ordering::Relaxed));
            if !playing {
                vol = target;
                for s in data.iter_mut() {
                    *s = 0.0;
                }
                return;
            }
            if let Ok(mut r) = ring.lock() {
                for frame in data.chunks_mut(channels) {
                    let raw_l = r.samples.pop_front().unwrap_or(0.0);
                    let raw_r = r.samples.pop_front().unwrap_or(0.0);
                    let (eq_l, eq_r) = r.eq.process_stereo(raw_l, raw_r);
                    vol = if (target - vol).abs() < 1e-5 { target } else { vol + (target - vol) * glide };
                    if !frame.is_empty() {
                        frame[0] = eq_l * vol;
                    }
                    if frame.len() > 1 {
                        frame[1] = eq_r * vol;
                    }
                    for extra in frame.iter_mut().skip(2) {
                        *extra = 0.0;
                    }
                }
            } else {
                for s in data.iter_mut() {
                    *s = 0.0;
                }
            }
        },
        |err| tracing::error!("CPAL stream error: {err}"),
        None,
    )?;
    Ok((stream, chosen_sr))
}
