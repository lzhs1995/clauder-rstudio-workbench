#!/usr/bin/env python3
"""核对第五章历史模板，或向下一次原生验收提供输入摘要。只读，不启动引擎。"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "assets/native_acceptance_20261115.json"
SUPPLEMENT = "assets/ch5_native_inputs_20261215.json"
CH5_SCRIPTS = (
    "scripts/ch5_mediation_moderation.R",
    "scripts/ch5_synthetic_data.R",
    "scripts/test_ch5_native_synthetic_20261105.R",
)
TEMPLATES = (
    "assets/ch5/counterfactual_mediation_template.txt",
    "assets/ch5/linear_mediation_template.txt",
    "assets/ch5/moderated_mediation_cat_template.txt",
    "assets/ch5/moderated_mediation_mg_template.txt",
)
# git show <commit>:skills/mplusautomation-guide/<path> 所得原始 LF 字节。
HISTORY = {
    "kind": "ch5_published_inputs_only_v1",
    "revision": "178dd1e979c5eaeddfd26947b94c032c183bd05e",
    "source": SOURCE,
    "source_sha256": "97b07966ec0e6758b47e7e1a75287bd142eb532ae1e9715e712e7d42546a18af",
    "native_rerun": "pending",
}
# 固定发布版本的路径与摘要，防止把随后编辑的模板一并刷入历史补件。
PUBLISHED_MAP_SHA256 = "37469c163d1dc5b4e5a3bc26ec11a6ca661e1fcd855b7535c8eddbbedd27cf1b"


def _read(root: Path, rel: str) -> bytes:
    path = root / rel
    if path.resolve() != root.resolve() / rel or not path.is_file():
        raise ValueError(f"{rel}: expected a regular, non-symlink input")
    return path.read_bytes()


def _digest(data: bytes) -> str:
    return hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()


def _unique(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise ValueError(f"duplicate key {key}")
        obj[key] = value
    return obj


def check_historical_receipt(root: Path = ROOT) -> list[str]:
    """其他家族继续引用旧回执时，仅核其原件，避免牵连已经迁出的模板。"""
    try:
        raw = _read(root, SOURCE)
        # Windows 整件自动转 CRLF 时允许还原，混合换行不属于这种检出。
        if b"\r\n" in raw and b"\n" in raw.replace(b"\r\n", b""):
            return [f"{SOURCE}: mixed line endings in historical receipt"]
        if _digest(raw) != HISTORY["source_sha256"]:
            return [f"{SOURCE}: historical receipt SHA-256 mismatch"]
        return []
    except (OSError, RuntimeError, ValueError) as exc:
        return [f"{SOURCE}: {exc}"]


def check_supplement(root: Path = ROOT) -> list[str]:
    """只为原 11 月回执核对发布时的四个模板。历史运行机没有记录模板摘要。"""
    issues = check_historical_receipt(root)
    if issues:
        return issues
    try:
        doc = json.loads(_read(root, SUPPLEMENT).decode("utf-8"), object_pairs_hook=_unique)
        if not isinstance(doc, dict):
            return [f"{SUPPLEMENT}: expected an object"]
        pins = doc.pop("template_sha256", None)
        if doc != HISTORY or not isinstance(pins, dict):
            return [f"{SUPPLEMENT}: invalid historical inputs or metadata"]
        errors = [f"{SUPPLEMENT}: missing {rel}" for rel in TEMPLATES if rel not in pins]
        for rel in TEMPLATES:
            if rel in pins and pins[rel] != _digest(_read(root, rel)):
                errors.append(f"{SUPPLEMENT}: {rel} differs from published template")
        canonical = json.dumps(pins, sort_keys=True, separators=(",", ":")).encode()
        if hashlib.sha256(canonical).hexdigest() != PUBLISHED_MAP_SHA256:
            errors.append(f"{SUPPLEMENT}: published template map SHA-256 mismatch")
        return errors
    except (OSError, RuntimeError, ValueError) as exc:
        return [f"{SUPPLEMENT}: {exc}"]


def prepare_inputs(root: Path = ROOT) -> dict:
    """下一轮从当前文件重新计算，允许有意更新的模板进入新一轮验收。"""
    paths = CH5_SCRIPTS + TEMPLATES
    return {"kind": "ch5_native_inputs_only_v1", "families": ["MED", "MODMED"],
            "code_sha256": {rel: _digest(_read(root, rel)) for rel in paths}}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", action="store_true", help="核对历史补件")
    mode.add_argument("--prepare", action="store_true", help="打印下一次验收的七项输入摘要")
    if parser.parse_args().prepare:
        print(json.dumps(prepare_inputs(), indent=2))
        return 0
    errors = check_supplement()
    print(json.dumps({"errors": errors, "scope": HISTORY["kind"], "native_rerun": "pending"}))
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
