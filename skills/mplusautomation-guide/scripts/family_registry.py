#!/usr/bin/env python3
"""mplusautomation-guide 家族注册表：校验、生成人读视图、核真实数据回执。

只用标准库。子命令：
  check [--strict] [--github]   校验 families.json、生成视图与回执；回执过期只警告（--strict 时算错误）
  render [--check]              生成 references/family-registry.md 与 SKILL.md 家族表；--check 只比对
  receipt-template FAMILY DATASET ROUTE   打印一份白名单回执骨架，code_sha256 按当前文件计算
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import math
import os
import re
import shlex
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

SKILL_ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = SKILL_ROOT.parents[1]
REGISTRY = SKILL_ROOT / "families.json"
REGISTRY_DOC = SKILL_ROOT / "references" / "family-registry.md"
SKILL_MD = SKILL_ROOT / "SKILL.md"
RECEIPT_DIR = SKILL_ROOT / "assets" / "real_data_receipts"
WORKFLOWS = REPO_ROOT / ".github" / "workflows"

TOP_KEYS = {"schema_version", "description", "routes", "adapters", "datasets", "execution", "tests", "families"}
CODE_STATUS = ("none", "doc_only", "template", "configurable")
EVIDENCE_KINDS = ("synthetic_compile", "native_synthetic", "real_data_swap", "historical_replay")
EVIDENCE_STATUS = ("pass", "archived_readback_only", "pending", "not_started", "not_applicable")
DATA_FORMATS = ("csv", "dta", "archived_dat", "in_memory")
ADAPTER_STATUS = ("implemented", "planned")
TEST_ARGS = ("skill_root", "scripts_dir", "out_dir", "engine", "python")
FAMILY_KEYS = {"aliases", "label_zh", "summary", "routes", "code_status", "data_formats", "docs",
               "acceptance_doc", "tests", "evidence", "freshness_files", "thesis_refs", "gaps"}
RECEIPT_REQUIRED = {"schema_version", "family", "dataset", "route", "generated_taipei", "data_sha256",
                    "code_sha256", "rows", "columns", "verdict", "evidence_logical_name"}
# 逐列缺失计数属于样本量以外的描述统计（规则 9），不在白名单里
RECEIPT_OPTIONAL = {"platform", "output_sha256", "column_names", "comparisons"}
# 本机路径（Mac/Linux 用户目录、Windows 盘符、WSL 共享路径）
PRIVATE_PATH = re.compile(r"/Users/[^\s/]+|/home/[^\s/]+|[A-Za-z]:[\\/]|\\\\wsl")
SHA256 = re.compile(r"[0-9a-f]{64}")
# 回执各字段的形状：标识符、列名、逻辑名都只收单行短文本，嵌套容器一律拒绝
REGISTRY_ID = re.compile(r"[A-Za-z][A-Za-z0-9_]{0,63}")
COLUMN_NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_.]{0,63}")
OUTPUT_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,63}")
TAIPEI_TIME = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\+08:00")
# 回执只写逻辑名，任何绝对路径形状（/opt/…、~/…、\\主机\…）都不收；注册表文本仍只用 PRIVATE_PATH
RECEIPT_ABS_PATH = re.compile(r"(?:^|[\s\"'(=:])~?/[^\s/]+/|\\\\[^\s\\]+\\")
LABEL_MAX = 120
PLATFORM_KEYS = {"os", "r", "mplus"}
COMPARISON_KEYS = {"verdict", "items", "max_abs_diff"}
SKILL_MARK = ("<!-- family-registry:start -->", "<!-- family-registry:end -->")
TAIPEI = timezone(timedelta(hours=8))
EVIDENCE_LABEL = {"pass": "pass", "archived_readback_only": "readback", "pending": "pending",
                  "not_started": "—", "not_applicable": "n/a"}


def load(path: Path = REGISTRY) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def sha256_text_file(path: Path) -> str:
    """按 LF 换行计算哈希，避免 Windows 检出的 CRLF 造成假过期。"""
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def _strings(value, where="families.json"):
    if isinstance(value, str):
        yield where, value
    elif isinstance(value, dict):
        for key, item in value.items():
            yield from _strings(key, where)
            yield from _strings(item, f"{where}.{key}")
    elif isinstance(value, list):
        for index, item in enumerate(value):
            yield from _strings(item, f"{where}[{index}]")


def _defines(path: Path, name: str) -> bool:
    text = path.read_text(encoding="utf-8")
    if path.suffix == ".R":
        return re.search(rf"(?m)^{re.escape(name)}\s*<-\s*function\b", text) is not None
    return re.search(rf"(?m)^def {re.escape(name)}\(", text) is not None


def _rel_file(rel, where, errors, root=SKILL_ROOT, must_exist=True) -> Path | None:
    """路径必须相对 skill 根、不得越界，且（默认）文件存在。"""
    if not isinstance(rel, str) or not rel or rel.startswith("/") or ".." in Path(rel).parts or "\\" in rel:
        errors.append(f"{where}: invalid relative path {rel!r}")
        return None
    path = root / rel
    if must_exist and not path.is_file():
        errors.append(f"{where}: missing file {rel}")
        return None
    return path


def _entry(spec, where, errors, root):
    if not isinstance(spec, str) or ":" not in spec:
        errors.append(f"{where}: entry must be 'file:function', got {spec!r}")
        return
    rel, name = spec.rsplit(":", 1)
    path = _rel_file(rel, where, errors, root)
    if path is not None and not _defines(path, name):
        errors.append(f"{where}: {rel} does not define {name}")


RUN_KEY = re.compile(r"^(\s*)(-\s+)?run:(.*)$")
NEVER_IF = re.compile(r"^\s*(?:-\s+)?if:\s*(?:false|'false'|\"false\"|\$\{\{\s*false\s*\}\})\s*(?:#.*)?$")
BLOCK_HEADER = re.compile(r"^(\s*)(?:-\s+)?[^\s#][^:]*:\s*[|>][0-9+-]*\s*(?:#.*)?$")
# 单行条件或循环里排在命令前的 shell 保留字
SHELL_PREFIX_WORDS = {"then", "do", "else", "elif"}


def _indent(line: str) -> int:
    return len(line) - len(line.lstrip(" "))


def _block_scalar_lines(lines: list[str]) -> set[int]:
    """属于某个 `key: |` / `key: >` 正文的行号；这些行是文本，不是 YAML 键。"""
    inside: set[int] = set()
    for index, line in enumerate(lines):
        header = BLOCK_HEADER.match(line)
        if not header or index in inside:
            continue
        key_indent = _indent(line) + (len(line.lstrip(" ")) - len(line.lstrip(" ").lstrip("-").lstrip()))
        for following in range(index + 1, len(lines)):
            if lines[following].strip() and _indent(lines[following]) <= key_indent:
                break
            inside.add(following)
    return inside


def _disabled_job_spans(lines: list[str]) -> list[range]:
    """`jobs:` 下直接写了 `if: false` 的 job 所占的行范围。"""
    spans: list[range] = []
    starts = [i for i, line in enumerate(lines) if re.match(r"^jobs:\s*(?:#.*)?$", line)]
    if not starts:
        return spans
    # jobs 段到下一个顶层键为止
    stop = next((i for i in range(starts[0] + 1, len(lines))
                 if lines[i].strip() and _indent(lines[i]) == 0 and not lines[i].startswith("#")), len(lines))
    body = range(starts[0] + 1, stop)
    job_indent = next((_indent(lines[i]) for i in body if lines[i].strip() and not lines[i].lstrip().startswith("#")), None)
    if not job_indent:
        return spans
    heads = [i for i in body if lines[i].strip() and _indent(lines[i]) == job_indent and not lines[i].lstrip().startswith("#")]
    for number, head in enumerate(heads):
        end = heads[number + 1] if number + 1 < len(heads) else len(lines)
        keys = [lines[i] for i in range(head + 1, end) if lines[i].strip() and _indent(lines[i]) > job_indent]
        key_indent = min((_indent(k) for k in keys), default=None)
        if any(_indent(k) == key_indent and NEVER_IF.match(k) for k in keys):
            spans.append(range(head, end))
    return spans


def _strip_yaml_comment(value: str) -> str:
    """去掉 YAML 行尾注释（引号外、前面是空白的 #）。"""
    quote = None
    for index, char in enumerate(value):
        if quote:
            quote = None if char == quote else quote
        elif char in "'\"":
            quote = char
        elif char == "#" and (index == 0 or value[index - 1].isspace()):
            return value[:index]
    return value


def _yaml_scalar(value: str) -> str:
    value = value.strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in "'\"":
        return value[1:-1].replace("''", "'") if value[0] == "'" else value[1:-1]
    return value


def _run_blocks(text: str) -> list[str]:
    """取出 workflow 各步骤 `run:` 的脚本正文；注释、name、echo 文字都不是调用。

    只处理 GitHub workflow 常见写法：单行 run 与 |、> 块标量（可带 -/+）。
    step 或 job 写死 `if: false` 的不计；其他 if 条件不求值。
    这是防误接线的静态检查：不解析 shell 的 heredoc、字符串、条件与函数，以 CI 实际运行日志为准。
    """
    lines = text.splitlines()
    blocks: list[str] = []
    in_text = _block_scalar_lines(lines)
    disabled_jobs = _disabled_job_spans(lines)
    for index, line in enumerate(lines):
        match = RUN_KEY.match(line)
        # 其他键的块标量正文里出现的 run: 只是文本；整个 job 写死 if: false 时其中步骤都不执行
        if not match or index in in_text or any(index in span for span in disabled_jobs):
            continue
        key_indent = len(match.group(1)) + len(match.group(2) or "")
        step_start = len(match.group(1)) if match.group(2) else None
        value = _strip_yaml_comment(match.group(3)).strip()
        if value[:1] in ("|", ">"):
            body, indent = [], None
            for following in lines[index + 1:]:
                if not following.strip():
                    body.append("")
                    continue
                current = len(following) - len(following.lstrip(" "))
                if indent is None:
                    if current <= key_indent:
                        break
                    indent = current
                if current < indent:
                    break
                body.append(following[indent:])
            script = "\n".join(body) if value[0] == "|" else _fold(body)
        else:
            script = _yaml_scalar(value)
        if not _step_disabled(lines, index, step_start, key_indent):
            blocks.append(script)
    return blocks


def _fold(body: list[str]) -> str:
    # 折叠块标量：非空行以空格连接，空行变换行
    return "\n".join(" ".join(part.split("\n")) for part in "\n".join(body).split("\n\n"))


def _step_disabled(lines: list[str], index: int, step_start, key_indent: int) -> bool:
    """同一步骤内（从步骤的 `-` 行到下一个同级 `-`）有写死的 if: false。"""
    start = index
    if step_start is None:
        # 向上找本步骤的 `-` 行：缩进必须小于 run 键，避免误认 with: 里的列表项
        while start > 0 and not (re.match(r"^\s*-\s", lines[start])
                                 and len(lines[start]) - len(lines[start].lstrip(" ")) < key_indent):
            start -= 1
        step_start = len(lines[start]) - len(lines[start].lstrip(" "))
    end = index + 1
    while end < len(lines):
        stripped = lines[end].lstrip(" ")
        current = len(lines[end]) - len(stripped)
        if stripped and current <= step_start and not stripped.startswith("#"):
            break
        end += 1
    return any(NEVER_IF.match(lines[i]) for i in range(start, end)
               if len(lines[i]) - len(lines[i].lstrip(" ")) in (step_start, key_indent))


def _commands(script: str):
    """把 shell 脚本切成简单命令（按 ; & | 换行 括号分隔），去掉开头的 VAR=value。"""
    for line in script.replace("\\\n", " ").splitlines():
        lexer = shlex.shlex(line, posix=True, punctuation_chars=";&|()")
        lexer.whitespace_split = True
        try:
            tokens = list(lexer)
        except ValueError:
            continue
        command: list[str] = []
        for token in tokens + [";"]:
            if token and set(token) <= set(";&|()"):
                while command and (re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*=.*", command[0])
                                   or command[0] in SHELL_PREFIX_WORDS):
                    command.pop(0)
                if command:
                    yield command
                command = []
            else:
                command.append(token)


def _program(token: str) -> str:
    name = token.replace("\\", "/").rsplit("/", 1)[-1].lower()
    return name[:-4] if name.endswith(".exe") else name


def _invokes(command: list[str], workflow: str, test: dict) -> bool:
    program, args = _program(command[0]), command[1:]
    positional = [a for a in args if not a.startswith("-")]
    if test["lang"] == "R":
        # R 测试由注册表驱动脚本统一调用：Rscript <...>/run_family_ci_tests.R <本 workflow 文件名> <输出根>
        return (program == "rscript" and len(positional) >= 2
                and Path(positional[0].replace("\\", "/")).name == "run_family_ci_tests.R" and positional[1] == workflow)
    if not re.fullmatch(r"python(?:3(?:\.\d+)?)?|py", program):
        return False
    target = Path(test["path"])
    if "-m" in args:
        module = args[args.index("-m") + 1:]
        if module[:1] != ["unittest"]:
            return False
        names = [a for a in module[1:] if not a.startswith("-")]
        # unittest discover 只按目录与模式收集，不算点名调用
        return "discover" not in names and any(
            n.replace("\\", "/").rsplit("/", 1)[-1].removesuffix(".py").rsplit(".", 1)[-1] == target.stem for n in names)
    if "-c" in args:
        return False
    return bool(positional) and Path(positional[0].replace("\\", "/")).name == target.name


def _workflow_invokes(text: str, workflow: str, test: dict) -> bool:
    """workflow 某个会执行的 run 步骤里，确有调用该测试的命令。"""
    return any(_invokes(command, workflow, test) for block in _run_blocks(text) for command in _commands(block))


def validate(reg: dict, root: Path = SKILL_ROOT, repo: Path = REPO_ROOT) -> tuple[list[str], list[str]]:
    """返回 (errors, warnings)。errors 让 CI 失败；warnings 只提示。"""
    errors: list[str] = []
    warnings: list[str] = []
    if set(reg) != TOP_KEYS:
        errors.append(f"top-level keys must be {sorted(TOP_KEYS)}, got {sorted(reg)}")
        return errors, warnings
    if reg["schema_version"] != 1:
        errors.append("schema_version must be 1")
    for where, text in _strings(reg):
        if PRIVATE_PATH.search(text):
            errors.append(f"{where}: local absolute path is not allowed in a public registry")
    for rid, route in reg["routes"].items():
        for spec in route.get("entry_functions", []):
            _entry(spec, f"routes.{rid}", errors, root)
        if route.get("config_example"):
            _rel_file(route["config_example"], f"routes.{rid}.config_example", errors, root)
        for doc in route.get("docs", []):
            _rel_file(doc, f"routes.{rid}.docs", errors, root)
    for aid, adapter in reg["adapters"].items():
        if adapter.get("status") not in ADAPTER_STATUS:
            errors.append(f"adapters.{aid}: status must be one of {ADAPTER_STATUS}")
        if adapter.get("status") == "implemented" and not adapter.get("entry_functions"):
            errors.append(f"adapters.{aid}: implemented adapter needs entry_functions")
        for spec in adapter.get("entry_functions", []):
            _entry(spec, f"adapters.{aid}", errors, root)
        for fmt in adapter.get("formats", []):
            if fmt not in DATA_FORMATS:
                errors.append(f"adapters.{aid}: unknown format {fmt}")
        for doc in adapter.get("docs", []):
            _rel_file(doc, f"adapters.{aid}.docs", errors, root)
    for did, dataset in reg["datasets"].items():
        if dataset.get("variable_map_template"):
            _rel_file(dataset["variable_map_template"], f"datasets.{did}", errors, root)
        for doc in dataset.get("docs", []):
            _rel_file(doc, f"datasets.{did}.docs", errors, root)
    for eid, layer in reg["execution"].items():
        for rel in layer.get("scripts", []) + layer.get("docs", []):
            _rel_file(rel, f"execution.{eid}", errors, root)
    _validate_tests(reg["tests"], errors, root, repo)
    _validate_families(reg, errors, warnings, root)
    _validate_test_ownership(reg, errors)
    return errors, warnings


def _validate_tests(tests: dict, errors: list[str], root: Path, repo: Path) -> None:
    for tid, test in tests.items():
        where = f"tests.{tid}"
        path = _rel_file(test.get("path"), where, errors, root)
        if test.get("lang") not in ("R", "python"):
            errors.append(f"{where}: lang must be R or python")
            continue
        if not isinstance(test.get("needs_mplus"), bool):
            errors.append(f"{where}: needs_mplus must be true or false")
        bad_os = [o for o in test.get("ci_os", []) if o not in ("Linux", "macOS", "Windows")]
        if bad_os:
            errors.append(f"{where}: ci_os values must be Linux, macOS or Windows; got {bad_os}")
        bad_args = [a for a in test.get("args", []) if a not in TEST_ARGS]
        if bad_args:
            errors.append(f"{where}: unknown args {bad_args}; allowed {TEST_ARGS}")
        if path is not None and test.get("function") and not _defines(path, test["function"]):
            errors.append(f"{where}: {test['path']} does not define {test['function']}")
        workflow = test.get("ci")
        if workflow is None:
            continue
        if test.get("needs_mplus"):
            errors.append(f"{where}: a test that needs Mplus cannot run on hosted CI")
        if test["lang"] == "R" and not test.get("function"):
            errors.append(f"{where}: CI R tests need a function name for the registry runner")
        if not (repo / ".github" / "workflows" / workflow).is_file():
            errors.append(f"{where}: CI workflow {workflow} does not exist")
        elif not _workflow_invokes((repo / ".github" / "workflows" / workflow).read_text(encoding="utf-8"), workflow, test):
            errors.append(f"{where}: {workflow} does not invoke {test['path']} in an executed run step")
    registered = {t.get("path") for t in tests.values()}
    for path in sorted((root / "scripts").glob("test_*")):
        rel = f"scripts/{path.name}"
        if rel not in registered:
            errors.append(f"scripts test {rel} is not registered in families.json tests")


def _validate_families(reg: dict, errors: list[str], warnings: list[str], root: Path) -> None:
    names: dict[str, str] = {}
    for fid, fam in reg["families"].items():
        where = f"families.{fid}"
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", fid):
            errors.append(f"{where}: family id must be letters, digits or underscore")
        if set(fam) != FAMILY_KEYS:
            errors.append(f"{where}: keys must be {sorted(FAMILY_KEYS)}; diff {sorted(set(fam) ^ FAMILY_KEYS)}")
            continue
        for name in [fid] + fam["aliases"]:
            key = name.casefold()
            if key in names:
                errors.append(f"{where}: name {name!r} already used by {names[key]}")
            names[key] = fid
        for route in fam["routes"]:
            if route not in reg["routes"]:
                errors.append(f"{where}: unknown route {route}")
        if fam["code_status"] not in CODE_STATUS:
            errors.append(f"{where}: code_status must be one of {CODE_STATUS}")
        for fmt in fam["data_formats"]:
            if fmt not in DATA_FORMATS:
                errors.append(f"{where}: unknown data format {fmt}")
        for rel in fam["docs"] + fam["freshness_files"] + ([fam["acceptance_doc"]] if fam["acceptance_doc"] else []):
            _rel_file(rel, where, errors, root)
        for tid in fam["tests"]:
            if tid not in reg["tests"]:
                errors.append(f"{where}: unknown test {tid}")
        ci_tests = [t for t in fam["tests"] if reg["tests"].get(t, {}).get("ci")]
        if fam["code_status"] == "configurable":
            if not any(reg["routes"].get(r, {}).get("entry_functions") for r in fam["routes"]):
                errors.append(f"{where}: configurable family needs a route with entry functions")
            if not ci_tests:
                errors.append(f"{where}: configurable family needs at least one CI test")
        if fam["code_status"] != "none" and not fam["docs"]:
            errors.append(f"{where}: families with code need docs")
        _validate_evidence(fid, fam, reg, errors, root)


def _validate_test_ownership(reg: dict, errors: list[str]) -> None:
    """反向校验：每个登记的测试至少被一个家族引用，或用 shared_purpose 写明它不属于家族、用途是什么。"""
    owned = {tid for fam in reg["families"].values() if isinstance(fam.get("tests"), list)
             for tid in fam["tests"] if isinstance(tid, str)}
    for tid, test in reg["tests"].items():
        where = f"tests.{tid}"
        if "shared_purpose" in test:
            if not _label(test["shared_purpose"]):
                errors.append(f"{where}: shared_purpose must be a one-line string of at most {LABEL_MAX} characters")
            elif tid in owned:
                # 两种说法同时存在时，读者不知道它算不算家族证据
                errors.append(f"{where}: has shared_purpose but is also listed by a family; keep one")
        elif tid not in owned:
            errors.append(f"{where}: no family lists this test; add it to a family's tests or set shared_purpose")


def _validate_evidence(fid: str, fam: dict, reg: dict, errors: list[str], root: Path) -> None:
    evidence = fam["evidence"]
    where = f"families.{fid}.evidence"
    if set(evidence) != set(EVIDENCE_KINDS):
        errors.append(f"{where}: kinds must be exactly {EVIDENCE_KINDS}")
        return
    for kind in EVIDENCE_KINDS:
        item = evidence[kind]
        status, source = item.get("status"), item.get("source")
        if status not in EVIDENCE_STATUS:
            errors.append(f"{where}.{kind}: status must be one of {EVIDENCE_STATUS}")
            continue
        if status not in ("pass", "archived_readback_only"):
            continue
        if not source:
            errors.append(f"{where}.{kind}: {status} needs a source (test id or skill file)")
        elif kind == "real_data_swap":
            # 真实换源的 pass 只能由白名单回执作证
            path = _rel_file(source, f"{where}.{kind}", errors, root)
            if path is not None and Path(source).parent != Path("assets/real_data_receipts"):
                errors.append(f"{where}.{kind}: source must be a receipt under assets/real_data_receipts/")
            elif path is not None:
                # 回执本身无效（结构、身份或比较矛盾）时，同样不能为 pass 作证；明细由 check_receipts 报
                receipt, found = _read_receipt(path, reg)
                if found or receipt.get("family") != fid or receipt.get("verdict") != "PASS":
                    errors.append(f"{where}.{kind}: receipt must be a valid PASS receipt for {fid}")
        elif not isinstance(source, str):
            errors.append(f"{where}.{kind}: expected a test id or skill-relative file name")
        elif source in reg["tests"]:
            if not reg["tests"][source].get("ci"):
                errors.append(f"{where}.{kind}: test {source} is not run by any CI workflow")
        elif kind == "native_synthetic" and status == "pass" and not source.lower().endswith(".json"):
            errors.append(f"{where}.{kind}: pass requires a native JSON receipt or a CI test id")
        else:
            _rel_file(source, f"{where}.{kind}", errors, root)


def _count(value) -> bool:
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def _label(value, *, empty=False) -> bool:
    """单行短文本；嵌套对象、数组、数字都不算。"""
    return (isinstance(value, str) and (empty or value.strip() != "") and len(value) <= LABEL_MAX
            and "\n" not in value and "\r" not in value)


def _sha_map(value, key_ok) -> bool:
    return isinstance(value, dict) and all(
        key_ok(k) and isinstance(v, str) and SHA256.fullmatch(v) for k, v in value.items())


def _taipei_time(value) -> bool:
    if not isinstance(value, str) or not TAIPEI_TIME.fullmatch(value):
        return False
    try:
        datetime.fromisoformat(value)
    except ValueError:
        return False
    return True


def _rel_path_ok(rel) -> bool:
    return (isinstance(rel, str) and rel != "" and not rel.startswith("/") and "\\" not in rel
            and ".." not in Path(rel).parts and not PRIVATE_PATH.search(rel))


def validate_receipt(receipt, name: str = "receipt", reg: dict | None = None) -> list[str]:
    """白名单回执：顶层键、每个字段的类型和嵌套结构都锁定，所以估计值与 ID 没有地方可写。

    给出 reg 时另核身份：family、dataset、route 必须已登记，且 route 属于该家族。
    """
    errors: list[str] = []
    if not isinstance(receipt, dict):
        return [f"{name}: receipt must be a JSON object"]
    extra = set(receipt) - RECEIPT_REQUIRED - RECEIPT_OPTIONAL
    missing = RECEIPT_REQUIRED - set(receipt)
    if extra:
        errors.append(f"{name}: keys outside the public whitelist {sorted(extra)}")
    if missing:
        errors.append(f"{name}: missing keys {sorted(missing)}")
    if errors:
        return errors
    for where, text in _strings(receipt, name):
        if PRIVATE_PATH.search(text) or RECEIPT_ABS_PATH.search(text):
            errors.append(f"{where}: local absolute path is not allowed")
    if type(receipt["schema_version"]) is not int or receipt["schema_version"] != 1:
        errors.append(f"{name}: schema_version must be the integer 1")
    for key in ("family", "dataset", "route"):
        if not isinstance(receipt[key], str) or not REGISTRY_ID.fullmatch(receipt[key]):
            errors.append(f"{name}: {key} must be a registry id string")
    if not _taipei_time(receipt["generated_taipei"]):
        errors.append(f"{name}: generated_taipei must be a valid YYYY-MM-DDTHH:MM:SS+08:00 time")
    if receipt["verdict"] not in ("PASS", "FAIL"):
        errors.append(f"{name}: verdict must be PASS or FAIL")
    if not _label(receipt["evidence_logical_name"]):
        errors.append(f"{name}: evidence_logical_name must be a one-line string of at most {LABEL_MAX} characters")
    if not isinstance(receipt["data_sha256"], str) or not SHA256.fullmatch(receipt["data_sha256"]):
        errors.append(f"{name}: data_sha256 must be a lowercase sha256")
    if not receipt["code_sha256"] or not _sha_map(receipt["code_sha256"], _rel_path_ok):
        errors.append(f"{name}: code_sha256 must map skill-relative file paths to sha256 values")
    if "output_sha256" in receipt and not _sha_map(
            receipt["output_sha256"], lambda k: isinstance(k, str) and OUTPUT_NAME.fullmatch(k)):
        errors.append(f"{name}: output_sha256 must map short logical names to sha256 values")
    for key in ("rows", "columns"):
        if not _count(receipt[key]):
            errors.append(f"{name}: {key} must be a nonnegative integer")
    errors += _column_errors(receipt, name)
    errors += _comparison_errors(receipt, name)
    platform = receipt.get("platform", {})
    if not isinstance(platform, dict) or set(platform) - PLATFORM_KEYS or not all(
            _label(v, empty=True) for v in platform.values()):
        errors.append(f"{name}: platform may only contain os, r, mplus one-line strings")
    if reg is not None:
        errors += _identity_errors(receipt, name, reg)
    return errors


def _column_errors(receipt: dict, name: str) -> list[str]:
    errors: list[str] = []
    names = receipt.get("column_names")
    names_ok = isinstance(names, list) and all(isinstance(c, str) and COLUMN_NAME.fullmatch(c) for c in names)
    if "column_names" in receipt:
        if not names_ok:
            errors.append(f"{name}: column_names must be an array of variable-name strings")
        elif len(set(names)) != len(names):
            errors.append(f"{name}: column_names must not repeat")
        elif _count(receipt["columns"]) and len(names) != receipt["columns"]:
            errors.append(f"{name}: column_names has {len(names)} entries but columns is {receipt['columns']}")
    return errors


def _comparison_errors(receipt: dict, name: str) -> list[str]:
    if "comparisons" not in receipt:
        return []
    comparisons = receipt["comparisons"]
    if not isinstance(comparisons, dict) or set(comparisons) - COMPARISON_KEYS or "verdict" not in comparisons:
        return [f"{name}: comparisons must be an object with verdict and optionally items, max_abs_diff"]
    errors: list[str] = []
    if comparisons["verdict"] not in ("PASS", "FAIL"):
        errors.append(f"{name}: comparisons.verdict must be PASS or FAIL")
    if "items" in comparisons and not _count(comparisons["items"]):
        errors.append(f"{name}: comparisons.items must be a nonnegative integer count")
    diff = comparisons.get("max_abs_diff", 0)
    if isinstance(diff, bool) or not isinstance(diff, (int, float)) or not math.isfinite(diff) or diff < 0:
        errors.append(f"{name}: comparisons.max_abs_diff must be a finite nonnegative number")
    if receipt["verdict"] == "PASS" and comparisons["verdict"] != "PASS":
        # 比较明确失败（或无效）时，整份回执不得记成 PASS
        errors.append(f"{name}: verdict PASS contradicts comparisons.verdict {comparisons['verdict']!r}")
    return errors


def _identity_errors(receipt: dict, name: str, reg: dict) -> list[str]:
    family, dataset, route = (receipt.get(k) for k in ("family", "dataset", "route"))
    errors: list[str] = []
    fam = reg["families"].get(family) if isinstance(family, str) else None
    if fam is None:
        errors.append(f"{name}: unknown family {family!r}")
    if not isinstance(dataset, str) or dataset not in reg["datasets"]:
        errors.append(f"{name}: unknown dataset {dataset!r}")
    if not isinstance(route, str) or route not in reg["routes"]:
        errors.append(f"{name}: unknown route {route!r}")
    elif fam is not None and route not in fam.get("routes", []):
        errors.append(f"{name}: route {route} is not a route of family {family}")
    return errors


def _no_duplicate_keys(pairs):
    keys = [k for k, _ in pairs]
    if len(set(keys)) != len(keys):
        # 重复键时 json 默认取后一个值，人读到的和校验器核到的就不是同一个值
        raise ValueError(f"duplicate keys {sorted({k for k in keys if keys.count(k) > 1})}")
    return dict(pairs)


def _read_receipt(path: Path, reg: dict) -> tuple[dict | None, list[str]]:
    try:
        receipt = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_no_duplicate_keys)
    except ValueError as error:
        return None, [f"{path.name}: invalid JSON ({error})"]
    return receipt, validate_receipt(receipt, path.name, reg)


def _stale(receipt: dict, name: str, reg: dict, root: Path) -> list[str]:
    """回执记录的代码哈希与当前文件不一致时返回提示（过期只警告，--strict 时算错误）。"""
    expected = set(reg["families"][receipt["family"]]["freshness_files"])
    recorded = receipt["code_sha256"]
    found = []
    if set(recorded) != expected:
        found.append(f"{name}: code_sha256 files differ from {receipt['family']} freshness_files")
    for rel in sorted(expected & set(recorded)):
        target = root / rel
        if not target.is_file() or sha256_text_file(target) != recorded[rel]:
            found.append(f"{name}: {rel} changed since this receipt; rerun the real-data swap")
    return found


def check_receipts(reg: dict, root: Path = SKILL_ROOT) -> tuple[list[str], list[str], dict[str, list[str]]]:
    """校验目录下全部回执；返回 (errors, stale_warnings, 每个家族可计入覆盖的回执文件名)。

    只有结构、身份都有效、verdict 为 PASS 且代码哈希与当前文件一致的回执才计入覆盖；
    FAIL 回执可以保留，但不算换源成功，也不参与新鲜度检查。
    """
    errors: list[str] = []
    warnings: list[str] = []
    by_family: dict[str, list[str]] = {fid: [] for fid in reg["families"]}
    directory = root / "assets" / "real_data_receipts"
    for path in sorted(directory.glob("*.json")) if directory.is_dir() else []:
        receipt, found = _read_receipt(path, reg)
        if found:
            errors.extend(found)
            continue
        if receipt["verdict"] != "PASS":
            continue
        stale = _stale(receipt, path.name, reg, root)
        warnings.extend(stale)
        if not stale:
            by_family[receipt["family"]].append(path.name)
    return errors, warnings, by_family


# 原生验收有独立入口、夹具和验证器，真实换源 freshness_files 不能替代这些输入。
# 通过文件位置载入同级助手，同时支持命令行和隔离的 importlib 调用。
_ch5_spec = importlib.util.spec_from_file_location("ch5_native_inputs", Path(__file__).with_name("ch5_native_inputs.py"))
ch5 = importlib.util.module_from_spec(_ch5_spec)
_ch5_spec.loader.exec_module(ch5)

_APIM_NATIVE = {
    "assets/example_config_v2.R", "scripts/accept_apim_v2.R", "scripts/workflow.R", "scripts/results.R",
    "scripts/apim_v2_config.R", "scripts/apim_v2_data_adapter.R", "scripts/apim_v2_models.R",
    "scripts/apim_v2_runtime.R", "scripts/apim_v2_io.py", "scripts/mplus_queue.py",
    "scripts/mplus_queue_worker.R", "scripts/apim_resource_monitor.py", "scripts/process_ownership.py",
    "scripts/compile_template_bundle.R", "scripts/validate_apim_v2_native.py", "scripts/validate_benchmark.py",
    "scripts/windows_memory.py", "scripts/host_measured.py",
}
_CH7_NATIVE = {
    "scripts/ch7_mixture_syntax.R", "scripts/ch7_mixture_tools.R", "scripts/ch7_native_fixture_20261111.R",
    "scripts/ch7_source_entry_20261111.R", "scripts/ch7_step_chain_20261111.R",
}
_GROWTH_NATIVE = {"scripts/model_mapping.R", "scripts/growth_time_basis.R"}
_NATIVE_INPUTS = {
    **dict.fromkeys(("APIM", "APIMeM", "APIMoM", "APIMeMoM"), _APIM_NATIVE),
    **dict.fromkeys(("MED", "MODMED"), set(ch5.CH5_SCRIPTS + ch5.TEMPLATES)),
    **dict.fromkeys(("LPA_LCA", "LTA", "MS_LTA"), _CH7_NATIVE),
    "PP_LGCM": _GROWTH_NATIVE | {"scripts/test_pp_lgcm_compile_20261108.R"},
    "OTHER_GROWTH": _GROWTH_NATIVE | {"scripts/mplus_workflow.R", "scripts/test_other_growth_native_20261105.R",
                                       "scripts/test_other_growth_compile_20261105.R"},
}


def _native_coverage(source: str, families: list[str], code: dict, root: Path) -> list[str]:
    """合并共用同一份原生回执的家族输入，直接核必需路径，额外记录同样要核摘要。"""
    issues = []
    required = set()
    for fid in families:
        if fid not in _NATIVE_INPUTS:
            issues.append(f"{source}: no native input contract for {fid}")
        else:
            required.update(_NATIVE_INPUTS[fid])
    # 只认原件。补件核对的是当时发布的模板，无法证明当时运行机上的文件。
    if source == ch5.SOURCE:
        if {"MED", "MODMED"}.intersection(families):
            issues.extend(ch5.check_supplement(root))
            required.difference_update(ch5.TEMPLATES)
        else:
            issues.extend(ch5.check_historical_receipt(root))
        # 原件未记录 OTHER_GROWTH 的合成数据构造脚本。后续回执须直接补齐。
        if "OTHER_GROWTH" in families:
            required.discard("scripts/test_other_growth_compile_20261105.R")
    missing = sorted(required.difference(code))
    if missing:
        issues.append(f"{source}: native code_sha256 missing required inputs ({', '.join(families)}): "
                      + ", ".join(missing))
    return issues


def stale_native_receipts(reg: dict, root: Path = SKILL_ROOT) -> list[str]:
    """native_synthetic 以 JSON 回执作证时，核回执 code_sha256 与当前文件（过期只警告，--strict 时算错误）。

    同一份回执可为多个家族作证，按回执汇总只报一次；不存在的来源文件由 validate 报。
    """
    users: dict[str, list[str]] = {}
    for fid, fam in reg["families"].items():
        item = fam["evidence"].get("native_synthetic", {})
        source = item.get("source")
        if item.get("status") == "pass" and isinstance(source, str) and source.lower().endswith(".json") \
                and source not in reg["tests"]:
            users.setdefault(source, []).append(fid)
    found = []
    for source, families in users.items():
        path = root / source
        if not path.is_file():
            continue
        try:
            receipt = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_no_duplicate_keys)
            code = receipt.get("code_sha256")
        except ValueError as error:
            found.append(f"{source}: invalid native synthetic receipt JSON ({error})")
            continue
        except AttributeError:
            code = None
        if not _sha_map(code, _rel_path_ok) or not code:
            found.append(f"{source}: native synthetic receipt has no code_sha256 map; freshness cannot be checked")
            continue
        if receipt.get("status") not in ("PASS", "PASS_SYNTHETIC_SUPPORTED_SCOPE"):
            found.append(f"{source}: native synthetic evidence requires a PASS receipt")
        found.extend(_native_coverage(source, families, code, root))
        for rel in sorted(code):
            target = root / rel
            if not target.is_file() or sha256_text_file(target) != code[rel]:
                found.append(f"{source}: {rel} changed since this native synthetic receipt "
                             f"({', '.join(families)}); rerun native synthetic acceptance")
    return found


def receipt_template(reg: dict, family: str, dataset: str, route: str, root: Path = SKILL_ROOT) -> dict:
    fam = reg["families"][family]
    if not fam["freshness_files"]:
        # 没有登记产出代码的家族写不出可核新鲜度的回执，先在 families.json 登记 freshness_files
        raise ValueError(f"family {family} has no freshness_files; register the code that produced the run first")
    return {
        "schema_version": 1, "family": family, "dataset": dataset, "route": route,
        "generated_taipei": datetime.now(TAIPEI).isoformat(timespec="seconds"),
        "platform": {"os": "", "r": "", "mplus": ""},
        "data_sha256": "", "code_sha256": {rel: sha256_text_file(root / rel) for rel in fam["freshness_files"]},
        "output_sha256": {}, "rows": 0, "columns": 0, "column_names": [],
        "comparisons": {"verdict": "FAIL", "items": 0, "max_abs_diff": 0},
        "verdict": "FAIL", "evidence_logical_name": "",
    }


def _link(rel: str, from_dir: str) -> str:
    """把相对 skill 根的路径换成从 from_dir 出发的 markdown 链接。"""
    target = Path(rel)
    up = Path(os.path.relpath(target, from_dir)) if from_dir else target
    return f"[{target.name}]({up.as_posix()})"


def _test_run(test: dict) -> str:
    return "needs Mplus" if test["needs_mplus"] else "CI " + test["ci"] if test["ci"] else "local"


def _ev(item: dict) -> str:
    # 带限定说明的格子加 *，避免短表把有条件的结论读成无条件
    return EVIDENCE_LABEL[item["status"]] + ("*" if item.get("note") else "")


def render_doc(reg: dict) -> str:
    lines = [
        "# Model family registry",
        "",
        "<!-- Generated by scripts/family_registry.py render from families.json; do not edit by hand. -->",
        "",
        "Each family records its executable route, code status and evidence layer separately.",
        "`configurable` means a reviewed config compiler exists; `template` means a reviewed `[[init]]`",
        "template or external project driver is required; `doc_only` means the skill has guidance but",
        "no executable entry. Evidence values: `pass`, `readback` (archived outputs read and redrawn,",
        "no fresh estimation), `pending`, `—` (not started), `n/a`; `*` means the family section below",
        "states a limit on that evidence.",
        "",
        "For changing data sources or variables, follow",
        "[the source and variable swap contract](family-source-swap-contract.md).",
        "",
        "## Limits of the registry checks",
        "",
        "- CI wiring: `family_registry.py check` reads the commands of executed `run:` steps and skips steps or jobs",
        "  with a literal `if: false`. 静态接线检查不解析 shell heredoc/字符串里的命令，只防误接线，不防有意绕过；以 CI 实际运行日志为准。",
        "- Receipts: field types and identities are checked, but one-line text fields can still contain digits;",
        "  the public boundary scan is heuristic and human review remains the final check.",
        "",
        "| Family | Code | Routes | Synthetic compile | Native synthetic | Real-data swap | Historical replay |",
        "|---|---|---|---|---|---|---|",
    ]
    for fid, fam in reg["families"].items():
        ev = fam["evidence"]
        lines.append(f"| {fid} | {fam['code_status']} | {', '.join(fam['routes'])} | " +
                     " | ".join(_ev(ev[k]) for k in EVIDENCE_KINDS) + " |")
    for fid, fam in reg["families"].items():
        lines += ["", f"## {fid}", "", f"{fam['label_zh']}：{fam['summary']}", ""]
        if fam["aliases"]:
            lines.append(f"- Aliases: {', '.join(fam['aliases'])}")
        lines.append(f"- Data formats: {', '.join(fam['data_formats'])}")
        for route in fam["routes"]:
            entries = reg["routes"][route]["entry_functions"]
            lines.append(f"- Route `{route}`: " + (", ".join(f"`{e}`" for e in entries) or "no entry function"))
        if fam["docs"]:
            lines.append("- Docs: " + ", ".join(_link(d, "references") for d in fam["docs"]))
        if fam["acceptance_doc"]:
            lines.append(f"- Acceptance: {_link(fam['acceptance_doc'], 'references')}")
        tests = [reg["tests"][t] for t in fam["tests"]]
        if tests:
            lines.append("- Tests: " + ", ".join(f"`{t['path']}` ({_test_run(t)})" for t in tests))
        for kind in EVIDENCE_KINDS:
            item = fam["evidence"][kind]
            note = f"; {item['note']}" if item.get("note") else ""
            source = f"; source `{item['source']}`" if item.get("source") else ""
            lines.append(f"- {kind}: {item['status']}{source}{note}")
        if fam["thesis_refs"]:
            lines.append(f"- Thesis: {', '.join(fam['thesis_refs'])}")
        for gap in fam["gaps"]:
            lines.append(f"- Gap: {gap}")
    lines += ["", "## Shared layers", ""]
    for aid, adapter in reg["adapters"].items():
        lines.append(f"- Adapter `{aid}` ({adapter['status']}; {', '.join(adapter['formats'])}): " +
                     ", ".join(_link(d, "references") for d in adapter["docs"]))
    for did, dataset in reg["datasets"].items():
        template = f"template {_link(dataset['variable_map_template'], 'references')}; " if dataset["variable_map_template"] else ""
        lines.append(f"- Dataset `{did}`: {template}" + ", ".join(_link(d, "references") for d in dataset["docs"]))
    for eid, layer in reg["execution"].items():
        lines.append(f"- Execution `{eid}`: " + ", ".join(f"`{s}`" for s in layer["scripts"]) + "; " +
                     ", ".join(_link(d, "references") for d in layer["docs"]))
    # 不属于任何家族的测试单列用途，不计入家族证据
    for test in reg["tests"].values():
        if "shared_purpose" in test:
            lines.append(f"- Shared test `{test['path']}` ({_test_run(test)}): {test['shared_purpose']}")
    return "\n".join(lines) + "\n"


def render_skill_block(reg: dict) -> str:
    lines = [SKILL_MARK[0],
             "| Family | Code | Synthetic | Native | Real-data swap | Historical | Start here |",
             "|---|---|---|---|---|---|---|"]
    for fid, fam in reg["families"].items():
        ev = fam["evidence"]
        start = _link(fam["docs"][0], "") if fam["docs"] else "—"
        lines.append(f"| {fid} | {fam['code_status']} | " + " | ".join(_ev(ev[k]) for k in EVIDENCE_KINDS) + f" | {start} |")
    lines.append("")
    lines.append("`*`: the evidence has a stated limit; see [family-registry.md](references/family-registry.md).")
    lines.append(SKILL_MARK[1])
    return "\n".join(lines)


def replace_skill_block(skill_text: str, block: str) -> str:
    start, end = skill_text.find(SKILL_MARK[0]), skill_text.find(SKILL_MARK[1])
    if start < 0 or end < start or skill_text.count(SKILL_MARK[0]) != 1:
        raise ValueError("SKILL.md must contain exactly one family-registry marker block")
    return skill_text[:start] + block + skill_text[end + len(SKILL_MARK[1]):]


def render_outputs(reg: dict, root: Path = SKILL_ROOT) -> dict[Path, str]:
    skill = (root / "SKILL.md").read_text(encoding="utf-8").replace("\r\n", "\n")
    return {root / "references" / "family-registry.md": render_doc(reg),
            root / "SKILL.md": replace_skill_block(skill, render_skill_block(reg))}


def stale_renders(reg: dict, root: Path = SKILL_ROOT) -> list[str]:
    stale = []
    try:
        outputs = render_outputs(reg, root)
    except ValueError as error:
        return [f"SKILL.md ({error})"]
    for path, text in outputs.items():
        current = path.read_text(encoding="utf-8").replace("\r\n", "\n") if path.is_file() else None
        if current != text:
            stale.append(path.relative_to(root).as_posix())
    return stale


def _annotate(github: bool, level: str, message: str) -> None:
    print(f"::{level}::{message}" if github else f"{level.upper()}: {message}")


def uncovered_families(reg: dict, by_family: dict[str, list[str]]) -> list[str]:
    """真实换源覆盖只认可计入的回执：pass 的来源回执必须在 by_family 里（有效、PASS、未过期）。"""
    missing = []
    for fid, fam in reg["families"].items():
        item = fam["evidence"]["real_data_swap"]
        if item.get("status") == "not_applicable":
            continue
        source = Path(str(item.get("source", ""))).name
        if item.get("status") != "pass" or source not in by_family.get(fid, []):
            missing.append(fid)
    return missing


def _summary(reg: dict, by_family: dict[str, list[str]]) -> str:
    rows = ["### mplusautomation-guide real-data swap coverage", "",
            "| Family | real_data_swap | Fresh PASS receipts |", "|---|---|---|"]
    for fid, fam in reg["families"].items():
        rows.append(f"| {fid} | {fam['evidence']['real_data_swap']['status']} | {len(by_family.get(fid, []))} |")
    return "\n".join(rows) + "\n"


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    check = sub.add_parser("check")
    check.add_argument("--strict", action="store_true", help="treat stale or missing real-data receipts and stale native synthetic receipts as errors (release gate)")
    check.add_argument("--github", action="store_true", help="emit GitHub annotations and a job summary")
    render = sub.add_parser("render")
    render.add_argument("--check", action="store_true")
    template = sub.add_parser("receipt-template")
    template.add_argument("family")
    template.add_argument("dataset")
    template.add_argument("route")
    args = parser.parse_args(argv)
    reg = load()
    if args.command == "receipt-template":
        try:
            template = receipt_template(reg, args.family, args.dataset, args.route)
        except (KeyError, ValueError) as error:
            print(f"ERROR: {error}")
            return 1
        print(json.dumps(template, ensure_ascii=False, indent=1))
        return 0
    if args.command == "render":
        if args.check:
            stale = stale_renders(reg)
            for rel in stale:
                print(f"ERROR: {rel} is out of date; run python scripts/family_registry.py render")
            return 1 if stale else 0
        for path, text in render_outputs(reg).items():
            path.write_text(text, encoding="utf-8", newline="\n")
            print(f"wrote {path.relative_to(SKILL_ROOT).as_posix()}")
        return 0
    errors, warnings = validate(reg)
    receipt_errors, stale, by_family = check_receipts(reg)
    errors += receipt_errors + [f"{rel} is out of date; run python scripts/family_registry.py render" for rel in stale_renders(reg)]
    missing = uncovered_families(reg, by_family)
    if missing:
        warnings.append("families without a fresh PASS real-data swap receipt: " + ", ".join(missing))
    warnings += stale + stale_native_receipts(reg)
    for message in errors:
        _annotate(args.github, "error", message)
    for message in warnings:
        _annotate(args.github, "error" if args.strict else "warning", message)
    if args.github and os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as stream:
            stream.write(_summary(reg, by_family))
    print(f"family registry: {len(reg['families'])} families, {len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors or (args.strict and warnings) else 0


if __name__ == "__main__":
    raise SystemExit(main())
