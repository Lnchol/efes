use super::*;
use crate::{CodexWindow, Coordinator, DataClass, Job, Remaining, TaskKind, WorkerBoundary};
use std::cell::Cell;

const NOW: u64 = 20_000;
const MODEL: &str = "synthetic-verified-model";
const BOUNDARY: WorkerBoundary = WorkerBoundary {
    new_job: true,
    slot_available: true,
    native_required: false,
};

struct Mock<'a> {
    calls: &'a Cell<u32>,
    reply: Option<Response>,
}

impl Transport for Mock<'_> {
    fn send(&mut self, key: &str, request: ChatRequest<'_>) -> Result<Response, ()> {
        self.calls.set(self.calls.get() + 1);
        assert_eq!(key, "mock-key");
        assert_eq!(
            request.endpoint,
            "https://evren-llmapi.ssyz.org.tr/v1/chat/completions"
        );
        assert_eq!(request.model, MODEL);
        assert_eq!(request.reasoning_effort, "high");
        assert!(!request.stream && !request.evren_tools);
        assert_eq!(request.max_tokens, 192);
        assert!(!request.system_message.contains(key));
        assert_eq!(request.user_message, job().brief);
        self.reply.take().ok_or(())
    }
}

fn reply() -> Response {
    Response {
        model: MODEL.into(),
        text: "Two appointments moved to Monday.".into(),
        finished: true,
        tool_calls: false,
        usage: Some(Usage {
            input_tokens: 44,
            output_tokens: 7,
            included_charge_units: 1,
            paid_charge_units: 0,
        }),
    }
}

fn adapter<'a>(transport: &'a mut Mock<'_>) -> Evren<'a> {
    Evren {
        connection: Some(Connection {
            key: Some("mock-key"),
            evidence: Evidence {
                model: MODEL,
                terms_and_retention_verified: true,
                valid_until: NOW + 100,
                high_effort_text_model: true,
                paid_usage_blocked: true,
                max_included_charge: Some(2),
                included_credits_remaining: 2,
                quota_available: true,
            },
            transport,
        }),
    }
}

fn job() -> Job<'static> {
    Job {
        id: "summary-1",
        objective: "Summarize fixture bookings",
        brief: "Two studio appointments scheduled for Friday were moved to Monday.",
        kind: TaskKind::Summarize,
        data: DataClass::Synthetic,
    }
}

fn window(remaining: Remaining) -> CodexWindow<'static> {
    CodexWindow {
        account: "test-account",
        bucket: "codex",
        matches_active_route: true,
        remaining,
        duration_minutes: 300,
        sampled_at: NOW,
        resets_at: NOW + 80,
    }
}

#[test]
fn default_opt_out_and_unverified_live_adapter_block_requests() {
    let adapter = Evren::default();
    assert!(matches!(
        Coordinator::default().approve_manual(&adapter, BOUNDARY, &job(), NOW),
        Err(Blocked::Disabled)
    ));
    assert!(matches!(
        Coordinator::opt_in().approve_manual(&adapter, BOUNDARY, &job(), NOW),
        Err(Blocked::UnverifiedProvider)
    ));
}

#[test]
fn quota_boundary_41_40_39_with_exact_and_verified_rounding() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: None,
    };
    let adapter = adapter(&mut transport);
    for (remaining, expected) in [
        (Remaining::ExactBasisPoints(4_100), false),
        (Remaining::ExactBasisPoints(4_000), false),
        (Remaining::ExactBasisPoints(3_900), true),
        (Remaining::ExactBasisPoints(3_999), true),
        (Remaining::from_codex_used_percent(59), false),
        (Remaining::from_codex_used_percent(60), false),
        (Remaining::from_codex_used_percent(61), true),
        (Remaining::from_codex_used_percent(101), false),
    ] {
        let job = job();
        let window = window(remaining);
        let offer = Coordinator::opt_in().offer(&adapter, BOUNDARY, &job, &window, NOW);
        assert_eq!(offer.is_some(), expected);
    }
    assert_eq!(calls.get(), 0);
}

#[test]
fn unknown_stale_future_reset_and_mismatched_quota_are_ineligible() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: None,
    };
    let adapter = adapter(&mut transport);
    let job = job();
    let base = window(Remaining::RoundedPercent(39));
    for window in [
        window(Remaining::Unknown),
        CodexWindow {
            sampled_at: NOW - 16,
            ..base
        },
        CodexWindow {
            sampled_at: NOW + 1,
            ..base
        },
        CodexWindow {
            resets_at: NOW,
            ..base
        },
        CodexWindow {
            resets_at: NOW + 18_001,
            ..base
        },
        CodexWindow {
            matches_active_route: false,
            ..base
        },
        CodexWindow {
            duration_minutes: 10_080,
            ..base
        },
    ] {
        assert!(Coordinator::opt_in()
            .offer(&adapter, BOUNDARY, &job, &window, NOW)
            .is_none());
    }
    assert_eq!(calls.get(), 0);
}

#[test]
fn decline_spends_window_offer_and_next_window_can_offer_again() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: None,
    };
    let adapter = adapter(&mut transport);
    let mut lead = Coordinator::opt_in();
    let job = job();
    let first = window(Remaining::RoundedPercent(39));
    let offer = lead.offer(&adapter, BOUNDARY, &job, &first, NOW).unwrap();
    assert_eq!(offer.model(), MODEL);
    assert_eq!(offer.job().brief, job.brief);
    assert_eq!(offer.window().resets_at, first.resets_at);
    assert!(offer.respond(false).is_none());
    let different_job = Job {
        id: "summary-2",
        ..job
    };
    assert!(lead
        .offer(&adapter, BOUNDARY, &different_job, &first, NOW)
        .is_none());
    let next = CodexWindow {
        sampled_at: NOW + 80,
        resets_at: NOW + 160,
        ..first
    };
    assert!(lead
        .offer(&adapter, BOUNDARY, &different_job, &next, NOW + 80)
        .is_some());
    assert_eq!(calls.get(), 0);
}

#[test]
fn manual_approval_above_threshold_dispatches_one_bounded_summary() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: Some(reply()),
    };
    let mut adapter = adapter(&mut transport);
    let mut lead = Coordinator::opt_in();
    let job = job();
    assert!(lead
        .offer(
            &adapter,
            BOUNDARY,
            &job,
            &window(Remaining::RoundedPercent(41)),
            NOW
        )
        .is_none());
    let approval = lead.approve_manual(&adapter, BOUNDARY, &job, NOW).unwrap();
    let report = lead
        .dispatch(&mut adapter, BOUNDARY, approval, NOW)
        .unwrap();
    assert_eq!(report.model, MODEL);
    assert_eq!(report.untrusted_text, "Two appointments moved to Monday.");
    assert_eq!(
        (
            report.input_tokens,
            report.output_tokens,
            report.included_charge_units
        ),
        (44, 7, 1)
    );
    assert!(matches!(
        lead.approve_manual(&adapter, BOUNDARY, &job, NOW),
        Err(Blocked::AlreadyAttempted)
    ));
    let next = Job {
        id: "summary-2",
        ..job
    };
    assert!(matches!(
        lead.approve_manual(&adapter, BOUNDARY, &next, NOW),
        Err(Blocked::Exhausted)
    ));
    assert_eq!(calls.get(), 1);
}

#[test]
fn accepted_quota_offer_dispatches_only_the_approved_job_and_model() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: Some(reply()),
    };
    let mut adapter = adapter(&mut transport);
    let mut lead = Coordinator::opt_in();
    let job = job();
    let window = window(Remaining::RoundedPercent(39));
    let offer = lead.offer(&adapter, BOUNDARY, &job, &window, NOW).unwrap();
    assert!(lead.offer(&adapter, BOUNDARY, &job, &window, NOW).is_none());
    let approval = offer.respond(true).unwrap();
    adapter.connection.as_mut().unwrap().evidence.model = "different-model";
    assert!(matches!(
        lead.dispatch(&mut adapter, BOUNDARY, approval, NOW),
        Err(Blocked::UnsupportedModel)
    ));
    assert_eq!(calls.get(), 0);

    adapter.connection.as_mut().unwrap().evidence.model = MODEL;
    let next = CodexWindow {
        sampled_at: NOW + 80,
        resets_at: NOW + 160,
        ..window
    };
    let approval = lead
        .offer(&adapter, BOUNDARY, &job, &next, NOW + 80)
        .unwrap()
        .respond(true)
        .unwrap();
    assert!(lead
        .dispatch(&mut adapter, BOUNDARY, approval, NOW + 80)
        .is_ok());
    assert_eq!(calls.get(), 1);
}

#[test]
fn ineligible_jobs_and_missing_worker_boundary_never_prompt_or_send() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: None,
    };
    let adapter = adapter(&mut transport);
    let mut lead = Coordinator::opt_in();
    let window = window(Remaining::RoundedPercent(39));
    for (job, boundary) in [
        (
            Job {
                data: DataClass::Private,
                ..job()
            },
            BOUNDARY,
        ),
        (
            Job {
                kind: TaskKind::Other,
                ..job()
            },
            BOUNDARY,
        ),
        (
            job(),
            WorkerBoundary {
                new_job: false,
                ..BOUNDARY
            },
        ),
        (
            job(),
            WorkerBoundary {
                slot_available: false,
                ..BOUNDARY
            },
        ),
        (
            job(),
            WorkerBoundary {
                native_required: true,
                ..BOUNDARY
            },
        ),
    ] {
        assert!(lead.offer(&adapter, boundary, &job, &window, NOW).is_none());
        assert!(matches!(
            lead.approve_manual(&adapter, boundary, &job, NOW),
            Err(Blocked::IneligibleJob)
        ));
    }
    assert_eq!(calls.get(), 0);
}

#[test]
fn approved_offer_is_rechecked_before_send() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: None,
    };
    let mut adapter = adapter(&mut transport);
    let mut lead = Coordinator::opt_in();
    let job = job();
    let window = window(Remaining::RoundedPercent(39));
    let approval = lead
        .offer(&adapter, BOUNDARY, &job, &window, NOW)
        .unwrap()
        .respond(true)
        .unwrap();
    assert!(matches!(
        lead.dispatch(&mut adapter, BOUNDARY, approval, window.resets_at),
        Err(Blocked::ExpiredOffer)
    ));
    let approval = lead.approve_manual(&adapter, BOUNDARY, &job, NOW).unwrap();
    adapter
        .connection
        .as_mut()
        .unwrap()
        .evidence
        .paid_usage_blocked = false;
    assert!(matches!(
        lead.dispatch(&mut adapter, BOUNDARY, approval, NOW),
        Err(Blocked::PaidRoute)
    ));
    assert_eq!(calls.get(), 0);
}

#[test]
fn missing_key_exhaustion_unverified_terms_unsupported_model_and_paid_routes_send_nothing() {
    type Change = fn(&mut Connection<'_>);
    let cases: [(Change, Blocked); 8] = [
        (|connection| connection.key = None, Blocked::MissingKey),
        (
            |connection| connection.evidence.included_credits_remaining = 0,
            Blocked::Exhausted,
        ),
        (
            |connection| connection.evidence.quota_available = false,
            Blocked::Exhausted,
        ),
        (
            |connection| connection.evidence.terms_and_retention_verified = false,
            Blocked::UnverifiedProvider,
        ),
        (
            |connection| connection.evidence.valid_until = NOW,
            Blocked::UnverifiedProvider,
        ),
        (
            |connection| connection.evidence.max_included_charge = None,
            Blocked::UnverifiedProvider,
        ),
        (
            |connection| connection.evidence.model = "auto",
            Blocked::UnsupportedModel,
        ),
        (
            |connection| connection.evidence.paid_usage_blocked = false,
            Blocked::PaidRoute,
        ),
    ];
    let calls = Cell::new(0);
    let mut lead = Coordinator::opt_in();
    let job = job();
    for (change, expected) in cases {
        let mut transport = Mock {
            calls: &calls,
            reply: None,
        };
        let adapter = &mut adapter(&mut transport);
        change(adapter.connection.as_mut().unwrap());
        assert!(lead
            .offer(
                adapter,
                BOUNDARY,
                &job,
                &window(Remaining::RoundedPercent(39)),
                NOW
            )
            .is_none());
        assert_eq!(
            lead.approve_manual(adapter, BOUNDARY, &job, NOW).err(),
            Some(expected)
        );
    }
    assert_eq!(calls.get(), 0);
}

#[test]
fn provider_error_stops_without_a_retry_or_fallback() {
    let calls = Cell::new(0);
    let mut transport = Mock {
        calls: &calls,
        reply: None,
    };
    let mut adapter = adapter(&mut transport);
    let mut lead = Coordinator::opt_in();
    let job = job();
    let approval = lead.approve_manual(&adapter, BOUNDARY, &job, NOW).unwrap();
    assert!(matches!(
        lead.dispatch(&mut adapter, BOUNDARY, approval, NOW),
        Err(Blocked::ProviderError)
    ));
    assert!(matches!(
        lead.approve_manual(&adapter, BOUNDARY, &job, NOW),
        Err(Blocked::AlreadyAttempted)
    ));
    assert_eq!(calls.get(), 1);
}

#[test]
fn unexpected_model_tools_or_billing_are_rejected() {
    let mut paid = reply();
    paid.usage.as_mut().unwrap().paid_charge_units = 1;
    let mut over = reply();
    over.usage.as_mut().unwrap().included_charge_units = 3;
    for (response, expected) in [
        (
            Response {
                model: "different".into(),
                ..reply()
            },
            Blocked::InvalidResponse,
        ),
        (
            Response {
                tool_calls: true,
                ..reply()
            },
            Blocked::InvalidResponse,
        ),
        (
            Response {
                usage: None,
                ..reply()
            },
            Blocked::InvalidResponse,
        ),
        (over, Blocked::InvalidResponse),
        (paid, Blocked::PaidRoute),
    ] {
        let calls = Cell::new(0);
        let mut transport = Mock {
            calls: &calls,
            reply: Some(response),
        };
        let mut adapter = adapter(&mut transport);
        let mut lead = Coordinator::opt_in();
        let job = job();
        let approval = lead.approve_manual(&adapter, BOUNDARY, &job, NOW).unwrap();
        assert_eq!(
            lead.dispatch(&mut adapter, BOUNDARY, approval, NOW).err(),
            Some(expected)
        );
        assert!(adapter.connection.is_none());
        assert_eq!(calls.get(), 1);
    }
}

#[test]
fn invalid_response_variants_clear_connection() {
    for response in [
        Response {
            finished: false,
            ..reply()
        },
        Response {
            text: "   ".into(),
            ..reply()
        },
        Response {
            text: "x".repeat(MAX_REPORT_BYTES + 1),
            ..reply()
        },
    ] {
        let calls = Cell::new(0);
        let mut transport = Mock {
            calls: &calls,
            reply: Some(response),
        };
        let mut adapter = adapter(&mut transport);
        assert_eq!(
            adapter.summarize(job().brief).err(),
            Some(Blocked::InvalidResponse)
        );
        assert!(adapter.connection.is_none());
        assert_eq!(calls.get(), 1);
    }
}

#[test]
fn credit_underflow_is_blocked_and_clears_connection() {
    let calls = Cell::new(0);
    let mut response = reply();
    response.usage.as_mut().unwrap().included_charge_units = 2;
    let mut transport = Mock {
        calls: &calls,
        reply: Some(response),
    };
    let mut adapter = adapter(&mut transport);
    adapter
        .connection
        .as_mut()
        .unwrap()
        .evidence
        .included_credits_remaining = 1;
    assert_eq!(
        adapter.summarize(job().brief).err(),
        Some(Blocked::Exhausted)
    );
    assert!(adapter.connection.is_none());
    assert_eq!(calls.get(), 1);
}
