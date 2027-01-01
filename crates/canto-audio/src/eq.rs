use std::f32::consts::PI;

#[derive(Debug, Clone, Copy)]
struct BiquadCoeffs {
    b0: f32,
    b1: f32,
    b2: f32,
    a1: f32,
    a2: f32,
}

#[derive(Debug, Clone, Copy, Default)]
struct BiquadState {
    x1: f32,
    x2: f32,
    y1: f32,
    y2: f32,
}

impl BiquadState {
    #[inline]
    fn process(&mut self, x: f32, c: &BiquadCoeffs) -> f32 {
        let y = c.b0 * x + c.b1 * self.x1 + c.b2 * self.x2 - c.a1 * self.y1 - c.a2 * self.y2;
        self.x2 = self.x1;
        self.x1 = x;
        self.y2 = self.y1;
        self.y1 = y;
        y
    }
}

/// Real-time 10-band Apple Music peaking biquad equalizer (stereo, zero allocations)
pub struct TenBandEq {
    sample_rate: f32,
    enabled: bool,
    gains_db: [f32; 10],
    coeffs: [BiquadCoeffs; 10],
    state_l: [BiquadState; 10],
    state_r: [BiquadState; 10],
}

pub const EQ_FREQS_HZ: [f32; 10] = [32.0, 64.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];

impl TenBandEq {
    pub fn new(sample_rate: f32) -> Self {
        let mut eq = Self {
            sample_rate: sample_rate.max(8000.0),
            enabled: false,
            gains_db: [0.0; 10],
            coeffs: [BiquadCoeffs { b0: 1.0, b1: 0.0, b2: 0.0, a1: 0.0, a2: 0.0 }; 10],
            state_l: [BiquadState::default(); 10],
            state_r: [BiquadState::default(); 10],
        };
        eq.recompute();
        eq
    }

    pub fn set_sample_rate(&mut self, sr: f32) {
        if (self.sample_rate - sr).abs() > 1.0 && sr >= 8000.0 {
            self.sample_rate = sr;
            self.recompute();
        }
    }

    pub fn set_enabled(&mut self, enabled: bool) {
        self.enabled = enabled;
    }

    pub fn set_gains(&mut self, gains: [f32; 10]) {
        self.gains_db = gains;
        self.recompute();
    }

    fn recompute(&mut self) {
        let q = std::f32::consts::SQRT_2; // about one octave per band
        for i in 0..10 {
            let freq = EQ_FREQS_HZ[i].min(self.sample_rate * 0.45);
            let gain = self.gains_db[i].clamp(-12.0, 12.0);
            if gain.abs() < 0.05 {
                self.coeffs[i] = BiquadCoeffs { b0: 1.0, b1: 0.0, b2: 0.0, a1: 0.0, a2: 0.0 };
                continue;
            }
            let a = 10.0_f32.powf(gain / 40.0);
            let omega = 2.0 * PI * freq / self.sample_rate;
            let sin_w = omega.sin();
            let cos_w = omega.cos();
            let alpha = sin_w / (2.0 * q);

            let b0 = 1.0 + alpha * a;
            let b1 = -2.0 * cos_w;
            let b2 = 1.0 - alpha * a;
            let a0 = 1.0 + alpha / a;
            let a1 = -2.0 * cos_w;
            let a2 = 1.0 - alpha / a;

            self.coeffs[i] = BiquadCoeffs { b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0 };
        }
    }

    #[inline]
    pub fn process_stereo(&mut self, mut l: f32, mut r: f32) -> (f32, f32) {
        if !self.enabled {
            return (l, r);
        }
        for i in 0..10 {
            l = self.state_l[i].process(l, &self.coeffs[i]);
            r = self.state_r[i].process(r, &self.coeffs[i]);
        }
        (l.clamp(-1.0, 1.0), r.clamp(-1.0, 1.0))
    }
}
