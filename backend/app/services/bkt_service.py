"""Classic Bayesian Knowledge Tracing (Corbett & Anderson, 1995)."""

TOPICS = ("Phishing", "Smishing", "Vishing", "Pretexting", "Baiting")

# Default skill parameters used when a question does not override them.
P_L0 = 0.10  # prior probability the skill is already known
P_T = 0.10  # probability of learning after an opportunity
P_G = 0.20  # probability of a correct guess while unknown
P_S = 0.10  # probability of a slip while known
MAX_WRONG_DROP = 0.10  # largest P(L) decrease one wrong gameplay answer may cause

MASTERY_COLUMNS = {
    "Phishing": "mastery_phishing",
    "Smishing": "mastery_smishing",
    "Vishing": "mastery_vishing",
    "Pretexting": "mastery_pretexting",
    "Baiting": "mastery_baiting",
}

# Godot gameplay skills → official bkt_records / students columns.
SKILL_TO_TOPIC = {
    "phishing": "Phishing",
    "smishing": "Smishing",
    "vishing": "Vishing",
    "pretexting": "Pretexting",
    "baiting": "Baiting",
}


def clamp_pl(value: float) -> float:
    return min(0.99, max(0.01, float(value)))


def initial_pl(stored: float | None) -> float:
    """Fresh accounts store 0; start BKT from P(L0) instead of a dead prior."""
    if stored is None or stored <= 0:
        return P_L0
    return clamp_pl(stored)


def _evidence_posterior(
    p_l: float,
    is_correct: bool,
    p_g: float = P_G,
    p_s: float = P_S,
) -> float:
    p_l = clamp_pl(p_l)
    if is_correct:
        numer = p_l * (1.0 - p_s)
        denom = numer + (1.0 - p_l) * p_g
    else:
        numer = p_l * p_s
        denom = numer + (1.0 - p_l) * (1.0 - p_g)
    return numer / denom if denom > 0 else p_l


def update_pl(
    p_l: float,
    is_correct: bool,
    p_t: float = P_T,
    p_g: float = P_G,
    p_s: float = P_S,
) -> float:
    posterior = _evidence_posterior(p_l, is_correct, p_g=p_g, p_s=p_s)
    learned = clamp_pl(posterior + (1.0 - posterior) * p_t)
    if not is_correct:
        learned = clamp_pl(max(learned, clamp_pl(p_l) - MAX_WRONG_DROP))
    return learned


def _unclamped_evidence_posterior(
    p_l: float,
    is_correct: bool,
    p_g: float = P_G,
    p_s: float = P_S,
) -> float:
    """Raw Bayesian evidence update with no intermediate [0.01, 0.99] clamping."""
    if is_correct:
        numer = p_l * (1.0 - p_s)
        denom = numer + (1.0 - p_l) * p_g
    else:
        numer = p_l * p_s
        denom = numer + (1.0 - p_l) * (1.0 - p_g)
    return numer / denom if denom > 0 else p_l


def update_pl_diagnostic(
    p_l: float,
    is_correct: bool,
    p_g: float = P_G,
    p_s: float = P_S,
) -> float:
    """Pre-test only: Bayesian evidence update with no learning transition (P(T)=0)."""
    return clamp_pl(_evidence_posterior(p_l, is_correct, p_g=p_g, p_s=p_s))


def diagnostic_module_pl(
    prior_pl: float,
    question_results: dict[int, bool],
    lesson_map: tuple[tuple[int, ...], ...] | list[list[int]] | None = None,
    p_g: float = P_G,
    p_s: float = P_S,
) -> float:
    """Order-independent pre-test diagnostic BKT across lesson objectives.

    Folds unclamped Bayesian updates (P(T)=0) separately for each lesson in
    ``lesson_map``, averages the lesson posteriors, and clamps once at the end.
    """
    start_pl = clamp_pl(prior_pl)
    if lesson_map:
        lesson_qs: dict[int, list[int]] = {}
        for qid, lessons in enumerate(lesson_map, start=1):
            if qid not in question_results:
                continue
            for lesson_idx in lessons:
                lesson_qs.setdefault(lesson_idx, []).append(qid)
        lesson_posteriors: list[float] = []
        for lesson_idx in sorted(lesson_qs):
            p = start_pl
            for qid in sorted(lesson_qs[lesson_idx]):
                p = _unclamped_evidence_posterior(p, question_results[qid], p_g=p_g, p_s=p_s)
            lesson_posteriors.append(p)
        if lesson_posteriors:
            return clamp_pl(sum(lesson_posteriors) / len(lesson_posteriors))
    p = start_pl
    for qid in sorted(question_results):
        p = _unclamped_evidence_posterior(p, question_results[qid], p_g=p_g, p_s=p_s)
    return clamp_pl(p)


def average_pl(mastery: dict[str, float]) -> float:
    if not mastery:
        return 0.0
    return sum(mastery.values()) / len(mastery)


def official_topic(skill_id: str) -> str:
    raw = (skill_id or "phishing").strip()
    if raw in TOPICS:
        return raw
    return SKILL_TO_TOPIC.get(raw.lower(), "Phishing")


def gameplay_skill(topic: str) -> str:
    return str(topic or "Phishing").strip().lower() or "phishing"
