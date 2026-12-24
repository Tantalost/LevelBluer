import json
from pathlib import Path
import random
import re
import unittest

from app.data.pretest_questions import LESSON_MAP, MODULE_IDS, lesson_map_for_module, questions_for_module
from app.services.bkt_service import (
    P_G,
    P_S,
    P_T,
    diagnostic_module_pl,
    update_pl,
    update_pl_diagnostic,
)


def _godot_pretest_step(p_l: float, is_correct: bool) -> float:
    """Match PretestBank._update_pl_diagnostic + snappedf(..., 0.0001)."""
    p_l = min(0.99, max(0.01, p_l))
    if is_correct:
        numer = p_l * (1.0 - P_S)
        denom = numer + (1.0 - p_l) * P_G
    else:
        numer = p_l * P_S
        denom = numer + (1.0 - p_l) * (1.0 - P_G)
    posterior = numer / denom if denom > 0.0 else p_l
    clamped = min(0.99, max(0.01, posterior))
    return round(clamped, 4)


def _godot_diagnostic_module_pl(module_id: str, results: dict[int, bool], current_pl: float) -> float:
    """Mirror PretestBank.diagnostic_module_pl() for exact parity checks."""
    start_pl = 0.10 if current_pl <= 0.0 else min(0.99, max(0.01, current_pl))
    mapping = LESSON_MAP.get(module_id)
    if mapping:
        buckets: list[list[int]] = [[] for _ in range(6)]
        for i, lessons in enumerate(mapping):
            qid = i + 1
            if qid not in results:
                continue
            for lesson_idx in lessons:
                if 0 <= lesson_idx < 6:
                    buckets[lesson_idx].append(qid)
        total = 0.0
        count = 0
        for bucket in buckets:
            if not bucket:
                continue
            p = start_pl
            for qid in bucket:
                if results[qid]:
                    numer = p * (1.0 - P_S)
                    denom = numer + (1.0 - p) * P_G
                else:
                    numer = p * P_S
                    denom = numer + (1.0 - p) * (1.0 - P_G)
                p = numer / denom if denom > 0.0 else p
            total += p
            count += 1
        if count > 0:
            return round(min(0.99, max(0.01, total / count)), 4)
    p = start_pl
    for qid in sorted(results):
        if results[qid]:
            numer = p * (1.0 - P_S)
            denom = numer + (1.0 - p) * P_G
        else:
            numer = p * P_S
            denom = numer + (1.0 - p) * (1.0 - P_G)
        p = numer / denom if denom > 0.0 else p
    return round(min(0.99, max(0.01, p)), 4)


def _parse_gdscript_lesson_map() -> dict[str, tuple[tuple[int, ...], ...]]:
    path = Path(__file__).resolve().parents[2] / "frontend/src/data/pretest_bank.gd"
    src = path.read_text(encoding="utf-8")
    block = re.search(r"const LESSON_MAP: Dictionary = \{(.*?)\n\}", src, re.S)
    assert block is not None, "LESSON_MAP not found in pretest_bank.gd"
    parsed: dict[str, tuple[tuple[int, ...], ...]] = {}
    for mod_match in re.finditer(r'"(mod_\d+)":\s*(\[\[.+\]\])\s*,', block.group(1)):
        mid = mod_match.group(1)
        items = json.loads(mod_match.group(2))
        parsed[mid] = tuple(tuple(int(i) for i in entry) for entry in items)
    return parsed


class PretestDiagnosticBktTest(unittest.TestCase):
    def test_one_correct_pretest_answer_skips_learning(self):
        diagnostic = update_pl_diagnostic(0.10, True, p_g=P_G, p_s=P_S)
        learned = update_pl(0.10, True, p_t=P_T, p_g=P_G, p_s=P_S)
        self.assertAlmostEqual(diagnostic, 0.3333, places=4)
        self.assertAlmostEqual(learned, 0.4000, places=4)
        self.assertGreater(learned, diagnostic)

    def test_one_incorrect_pretest_answer_skips_learning(self):
        diagnostic = update_pl_diagnostic(0.10, False, p_g=P_G, p_s=P_S)
        learned = update_pl(0.10, False, p_t=P_T, p_g=P_G, p_s=P_S)
        self.assertAlmostEqual(diagnostic, 0.0137, places=4)
        self.assertGreater(learned, diagnostic)

    def test_trace_gameplay_still_applies_authored_p_t(self):
        once = update_pl(0.10, True, p_t=0.15, p_g=P_G, p_s=P_S)
        self.assertAlmostEqual(once, 0.4333, places=4)

    def test_backend_and_godot_pretest_sequences_match(self):
        answers = [
            True,
            False,
            True,
            True,
            False,
            True,
            False,
            False,
            True,
            True,
            True,
            False,
            True,
            False,
            True,
        ]
        backend = 0.10
        godot = 0.10
        for is_correct in answers:
            backend = round(update_pl_diagnostic(backend, is_correct), 4)
            godot = _godot_pretest_step(godot, is_correct)
            self.assertAlmostEqual(backend, godot, places=4)

    def test_lesson_map_matches_gdscript_and_covers_all_lessons(self):
        gd_map = _parse_gdscript_lesson_map()
        self.assertEqual(set(LESSON_MAP.keys()), set(MODULE_IDS))
        self.assertEqual(gd_map, LESSON_MAP)
        for module_id in MODULE_IDS:
            mapping = lesson_map_for_module(module_id)
            assert mapping is not None
            bank = questions_for_module(module_id)
            assert bank is not None
            self.assertEqual(len(mapping), 15)
            self.assertEqual([int(q["id"]) for q in bank], list(range(1, 16)))
            covered = {idx for entry in mapping for idx in entry}
            self.assertEqual(covered, {0, 1, 2, 3, 4, 5})

    def test_mod_01_regression_cases(self):
        mapping = lesson_map_for_module("mod_01")
        first_ten = {qid: qid <= 10 for qid in range(1, 16)}
        last_five = {qid: qid >= 11 for qid in range(1, 16)}
        first_twelve = {qid: qid <= 12 for qid in range(1, 16)}

        pl_10 = round(diagnostic_module_pl(0.10, first_ten, mapping), 4)
        pl_5 = round(diagnostic_module_pl(0.10, last_five, mapping), 4)
        pl_12 = round(diagnostic_module_pl(0.10, first_twelve, mapping), 4)

        self.assertAlmostEqual(pl_10, 0.2213, places=4)
        self.assertAlmostEqual(pl_5, 0.0109, places=4)
        self.assertLess(pl_5, 0.40)
        self.assertAlmostEqual(pl_12, 0.5150, places=4)
        self.assertGreater(pl_12, 0.40)
        self.assertLess(pl_12, 0.70)

    def test_diagnostic_module_pl_is_order_independent(self):
        mapping = lesson_map_for_module("mod_01")
        base_items = [(qid, qid in {1, 3, 4, 7, 9, 10, 12, 15}) for qid in range(1, 16)]
        normal = round(diagnostic_module_pl(0.10, dict(base_items), mapping), 4)
        reversed_val = round(diagnostic_module_pl(0.10, dict(reversed(base_items)), mapping), 4)
        rng = random.Random(12345)
        for _ in range(10):
            shuffled = list(base_items)
            rng.shuffle(shuffled)
            self.assertEqual(
                round(diagnostic_module_pl(0.10, dict(shuffled), mapping), 4),
                normal,
            )
        self.assertEqual(reversed_val, normal)

    def test_bounds_monotonicity_and_gdscript_parity_across_modules(self):
        rng = random.Random(99)
        for module_id in MODULE_IDS:
            mapping = lesson_map_for_module(module_id)
            all_wrong = {qid: False for qid in range(1, 16)}
            all_right = {qid: True for qid in range(1, 16)}
            self.assertEqual(round(diagnostic_module_pl(0.10, all_wrong, mapping), 4), 0.01)
            self.assertGreaterEqual(round(diagnostic_module_pl(0.10, all_right, mapping), 4), 0.80)
            self.assertEqual(
                round(diagnostic_module_pl(0.10, all_right, mapping), 4),
                _godot_diagnostic_module_pl(module_id, all_right, 0.10),
            )
            # Flipping any single wrong answer to right never lowers mastery.
            for _ in range(5):
                pattern = {qid: rng.random() < 0.5 for qid in range(1, 16)}
                before = diagnostic_module_pl(0.10, pattern, mapping)
                self.assertEqual(round(before, 4), _godot_diagnostic_module_pl(module_id, pattern, 0.10))
                for qid in range(1, 16):
                    if not pattern[qid]:
                        improved = dict(pattern)
                        improved[qid] = True
                        self.assertGreaterEqual(diagnostic_module_pl(0.10, improved, mapping), before)


if __name__ == "__main__":
    unittest.main()
