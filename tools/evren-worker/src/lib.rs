use std::collections::HashSet;

mod evren;

const THRESHOLD_BP: u16 = 4_000;
const MAX_SAMPLE_AGE: u64 = 15;
const MAX_BRIEF_BYTES: usize = 3_000;

#[derive(Clone, Copy)]
pub enum Remaining {
    ExactBasisPoints(u16),
    RoundedPercent(u8),
    Unknown,
}

impl Remaining {
    pub fn from_codex_used_percent(value: i32) -> Self {
        match value {
            0..=100 => Self::RoundedPercent((100 - value) as u8),
            _ => Self::Unknown,
        }
    }

    fn upper_bound(self) -> Option<u16> {
        match self {
            Self::ExactBasisPoints(value) if value <= 10_000 => Some(value),
            // Codex rounds usedPercent to the nearest integer before returning it.
            Self::RoundedPercent(value) if value <= 100 => {
                Some((u16::from(value) * 100 + 50).min(10_000))
            }
            _ => None,
        }
    }
}

pub struct CodexWindow<'a> {
    pub account: &'a str,
    pub bucket: &'a str,
    pub matches_active_route: bool,
    pub remaining: Remaining,
    pub duration_minutes: u16,
    pub sampled_at: u64,
    pub resets_at: u64,
}

impl CodexWindow<'_> {
    fn permits_offer(&self, now: u64) -> bool {
        self.matches_active_route
            && !self.account.is_empty()
            && !self.bucket.is_empty()
            && self.duration_minutes == 300
            && now
                .checked_sub(self.sampled_at)
                .is_some_and(|age| age <= MAX_SAMPLE_AGE)
            && self.resets_at > now
            && self.resets_at - now <= u64::from(self.duration_minutes) * 60
            && self
                .remaining
                .upper_bound()
                .is_some_and(|upper| upper < THRESHOLD_BP)
    }
}

#[derive(PartialEq, Eq)]
pub enum TaskKind {
    Summarize,
    Other,
}

#[derive(PartialEq, Eq)]
pub enum DataClass {
    Synthetic,
    Public,
    Private,
}

pub struct Job<'a> {
    pub id: &'a str,
    pub objective: &'a str,
    pub brief: &'a str,
    pub kind: TaskKind,
    pub data: DataClass,
}

impl Job<'_> {
    fn eligible(&self) -> bool {
        self.kind == TaskKind::Summarize
            && self.data != DataClass::Private
            && !self.id.trim().is_empty()
            && !self.objective.trim().is_empty()
            && !self.brief.trim().is_empty()
            && self.brief.len() <= MAX_BRIEF_BYTES
    }
}

#[derive(Clone, Copy)]
pub struct WorkerBoundary {
    pub new_job: bool,
    pub slot_available: bool,
    pub native_required: bool,
}

impl WorkerBoundary {
    fn permits_dispatch(self) -> bool {
        self.new_job && self.slot_available && !self.native_required
    }
}

#[derive(Debug, PartialEq, Eq)]
pub enum Blocked {
    Disabled,
    IneligibleJob,
    MissingKey,
    UnverifiedProvider,
    UnsupportedModel,
    PaidRoute,
    Exhausted,
    ExpiredOffer,
    AlreadyAttempted,
    ProviderError,
    InvalidResponse,
}

#[derive(Default)]
pub struct Coordinator {
    opted_in: bool,
    prompted: HashSet<(String, String, u64)>,
    attempted: HashSet<String>,
}

pub struct Offer<'a> {
    job: &'a Job<'a>,
    window: &'a CodexWindow<'a>,
    model: String,
}

impl<'a> Offer<'a> {
    pub fn job(&self) -> &Job<'_> {
        self.job
    }

    pub fn window(&self) -> &CodexWindow<'_> {
        self.window
    }

    pub fn model(&self) -> &str {
        &self.model
    }

    pub fn respond(self, approved: bool) -> Option<Approval<'a>> {
        approved.then_some(Approval {
            job: self.job,
            model: self.model,
            expires_at: Some(self.window.resets_at),
        })
    }
}

pub struct Approval<'a> {
    job: &'a Job<'a>,
    model: String,
    expires_at: Option<u64>,
}

impl Coordinator {
    pub fn opt_in() -> Self {
        Self {
            opted_in: true,
            ..Self::default()
        }
    }

    pub fn offer<'a>(
        &mut self,
        adapter: &Evren<'_>,
        boundary: WorkerBoundary,
        job: &'a Job<'a>,
        window: &'a CodexWindow<'a>,
        now: u64,
    ) -> Option<Offer<'a>> {
        if !window.permits_offer(now) {
            return None;
        }
        let model = self.preflight(adapter, boundary, job, now).ok()?.to_owned();
        self.prompted.retain(|(_, _, reset)| *reset > now);
        let key = (
            window.account.into(),
            window.bucket.into(),
            window.resets_at,
        );
        if !self.prompted.insert(key) {
            return None;
        }
        Some(Offer { job, window, model })
    }

    /// Call in response to an explicit owner request for this exact job and model.
    pub fn approve_manual<'a>(
        &self,
        adapter: &Evren<'_>,
        boundary: WorkerBoundary,
        job: &'a Job<'a>,
        now: u64,
    ) -> Result<Approval<'a>, Blocked> {
        let model = self.preflight(adapter, boundary, job, now)?.to_owned();
        Ok(Approval {
            job,
            model,
            expires_at: None,
        })
    }

    pub fn dispatch(
        &mut self,
        adapter: &mut Evren<'_>,
        boundary: WorkerBoundary,
        approval: Approval<'_>,
        now: u64,
    ) -> Result<Report, Blocked> {
        if approval.expires_at.is_some_and(|reset| reset <= now) {
            return Err(Blocked::ExpiredOffer);
        }
        let model = self.preflight(adapter, boundary, approval.job, now)?;
        if model != approval.model {
            return Err(Blocked::UnsupportedModel);
        }
        self.attempted.insert(approval.job.id.into());
        adapter.summarize(approval.job.brief)
    }

    fn preflight<'a>(
        &self,
        adapter: &'a Evren<'_>,
        boundary: WorkerBoundary,
        job: &Job<'_>,
        now: u64,
    ) -> Result<&'a str, Blocked> {
        if !self.opted_in {
            return Err(Blocked::Disabled);
        }
        if !boundary.permits_dispatch() || !job.eligible() {
            return Err(Blocked::IneligibleJob);
        }
        if self.attempted.contains(job.id) {
            return Err(Blocked::AlreadyAttempted);
        }
        adapter.preflight(now)
    }
}

pub use evren::{Evren, Report};
