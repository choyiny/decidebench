import asyncio
from dataclasses import replace

import pytest

from decidebench.baselines.random import RandomBaseline
from decidebench.dataset import Option, load_items
from decidebench.registry import ENTRIES, get_system, info
from tests.helpers import ITEM


def predict(system, item):
    return asyncio.run(system.predict(None, item))


def test_get_system_specs(monkeypatch):
    monkeypatch.setenv("TOGETHER_API_KEY", "x")
    monkeypatch.setenv("AISPACE_API_KEY", "x")
    assert get_system("tev.zero_shot").name == "tev.zero_shot"
    assert get_system("jev").name == "jev"
    assert get_system("random").name == "random"
    for bad in ("tev.shouty", "tev.careful", "deepseek.zero_shot", "random.zero_shot", "nope"):
        with pytest.raises(ValueError):
            get_system(bad, [ITEM])


def test_info_needs_no_api_keys(monkeypatch):
    monkeypatch.delenv("TOGETHER_API_KEY", raising=False)
    monkeypatch.delenv("AISPACE_API_KEY", raising=False)
    assert [info(e).kind for e in ENTRIES] == ["system"] * 50 + ["reference"] * 4 + ["baseline"]
    assert info("tev.zero_shot") is info("tev")
    assert info("random").pricing.cost(10**6, 10**6) == 0


def test_random_baseline_is_deterministic_per_seed():
    a, b, c = RandomBaseline(0), RandomBaseline(0), RandomBaseline(1)
    items = load_items()[:40]
    ka = [predict(a, it).key for it in items]
    assert ka == [predict(b, it).key for it in items]
    assert ka != [predict(c, it).key for it in items]
    p = predict(a, ITEM)
    assert p.key in ITEM.keys and p.latency_ms == 0 and p.input_tokens == 0
    assert p.probs == pytest.approx({k: 1 / 3 for k in ITEM.keys})


def test_registry_lists_decision_models_then_references(monkeypatch):
    monkeypatch.setenv("TOGETHER_API_KEY", "x")
    assert ENTRIES == ("jev", "jev-116", "jev-113", "clef", "clef-flash", "drex-max-v2-5", "drex-max-v2", "drex-max-v1-2", "drex-max", "drex-2", "drex", "reax-1", "s1-pro", "s1-fast", "openai-decisions", "gemini-decision-2", "gemini-decision-1", "ms-decision-1-1", "liquid-d1-2-ultra", "liquid-d1-2", "tev", "zeppelin-v1", "clef-2", "clef-27b", "nemotron-3-5-decision", "clef-flash-9b", "pplx-decider-v1-3", "pplx-decider", "pplx-decider-flash-v1-3", "pplx-decider-flash", "openjev-flash-9b", "imajev-4b", "yev0-4b", "yev1-4b", "yev3-35b-a3b", "yev2-35b-a3b", "yev2-35b-a3b-fp8", "decider-4b", "jevk5", "kev-4b", "kev-9b",
                       "decider-2b", "laya-typed", "clm", "julia-1", "jeff-800m", "jeff-2b", "jeff-gemma4",
                       "gliner-decide", "nimble-9b", "claude-opus-4-8", "deepseek", "deepseek-41", "glm-flash", "random")
    assert info("deepseek").kind == "reference"
    with pytest.raises(ValueError):
        get_system("deepseek.zero_shot")

def test_jev_label_carries_the_served_version():
    from decidebench.registry import versioned

    assert versioned(info("jev").label, "jev-1.14.0") == "Jev 1.14 (AI Space)"
    assert versioned(info("jev").label, "typesafe-jev-1.13.0") == "Jev 1.13 (AI Space)"
    assert versioned(info("jev").label, "jev-2.0.1") == "Jev 2.0.1 (AI Space)"
    assert versioned(info("jev").label, None) == "Jev (AI Space)"
