#!/usr/bin/env python3
"""Build and verify the standardized xs-repro delivery package metadata."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import platform
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable


SCHEMA_VERSION = 1
MANIFEST_EXCLUDES = {"manifest.json", "SHA256SUMS", "validation/integrity.json"}
SUMS_EXCLUDES = {"SHA256SUMS", "validation/integrity.json"}
MANIFEST_EXCLUDE_PREFIXES = ("run/wave_full/",)
SUMS_EXCLUDE_PREFIXES = ("run/wave_full/",)
WAVE_POLICY_VERSION = 1
FULL_WAVE_PREFIX = "run/wave_full/"
WINDOW_WAVE_PREFIX = "run/wave/"
WAVE_FILE_SUFFIXES = {".vcd", ".fst", ".fsdb"}
ALLOWED_CONSISTENCY_VERDICTS = {
    "consistent",
    "partially_consistent",
    "inconsistent",
    "inconclusive",
}
ALLOWED_CONSISTENCY_CONFIDENCE = {"high", "medium", "low"}
SHA256_RE = re.compile(r"^[0-9a-f]{64}$")
CORE_REQUIRED = (
    "README.md",
    "case/issue.json",
    "case/programs/programs.json",
    "run/result.json",
    "run/version.json",
    "report/run_report.md",
)
METADATA_REQUIRED = (
    "manifest.json",
    "SHA256SUMS",
    "environment/versions.json",
    "environment/dependencies.json",
    "validation/integrity.json",
    "validation/portability.json",
    "validation/reproduce.json",
)

PATH_KEYS = {
    "path",
    "binary",
    "elf",
    "disasm",
    "source",
    "assembly",
    "log",
    "build_log",
    "report",
    "folder",
    "case",
    "run",
    "report_dir",
    "config_evidence_file",
    "local_emu_path",
    "reference_library",
    "report_path",
    "source_path",
}
NFS_PATH_RE = re.compile(r"/nfs/home/[^/\s\"'`<>)]+(?:/[^\s\"'`<>)]*)?")
_HOME_TEXT = Path.home().resolve().as_posix().rstrip("/")
LOCAL_HOME_PATH_RE = (
    re.compile(re.escape(_HOME_TEXT) + r"(?:/[^\s\"'`<>)]*)?")
    if _HOME_TEXT
    else None
)
DELIVERY_DOC_PATHS = {"README.md", "manifest.json"}
_HASH_CACHE: dict[Path, tuple[int, int, str]] = {}


def find_private_absolute_paths(text: str) -> list[str]:
    matches = NFS_PATH_RE.findall(text)
    if LOCAL_HOME_PATH_RE is not None:
        matches.extend(LOCAL_HOME_PATH_RE.findall(text))
    return sorted(set(matches))


def now_iso() -> str:
    return datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds")


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
    os.replace(tmp, path)


def load_json(path: Path, default: Any = None) -> Any:
    try:
        return json.loads(path.read_text())
    except (OSError, json.JSONDecodeError):
        return default


def sha256_file(path: Path) -> str:
    resolved = path.resolve()
    try:
        stat = resolved.stat()
        cached = _HASH_CACHE.get(resolved)
        if cached and cached[0] == stat.st_mtime_ns and cached[1] == stat.st_size:
            return cached[2]
    except OSError:
        stat = None
    digest = hashlib.sha256()
    with resolved.open("rb") as handle:
        for chunk in iter(lambda: handle.read(4 * 1024 * 1024), b""):
            digest.update(chunk)
    value = digest.hexdigest()
    if stat is not None:
        _HASH_CACHE[resolved] = (stat.st_mtime_ns, stat.st_size, value)
    return value


def is_full_wave_relative(relative: str) -> bool:
    text = relative.replace("\\", "/")
    return text == "run/wave_full" or text.startswith(FULL_WAVE_PREFIX)


def is_manifest_excluded(relative: str) -> bool:
    return relative in MANIFEST_EXCLUDES or any(
        relative.startswith(prefix) for prefix in MANIFEST_EXCLUDE_PREFIXES
    )


def is_sums_excluded(relative: str) -> bool:
    return relative in SUMS_EXCLUDES or any(
        relative.startswith(prefix) for prefix in SUMS_EXCLUDE_PREFIXES
    )


def is_relative_to(path: Path, parent: Path) -> bool:
    try:
        path.resolve().relative_to(parent.resolve())
        return True
    except (OSError, ValueError):
        return False


def package_relative(value: str, root: Path) -> tuple[str | None, bool]:
    """Return (normalized path, is_inside_package) for a practical path string."""
    if not isinstance(value, str) or not value.strip():
        return None, False
    text = value.strip()
    candidate = Path(text)
    if not candidate.is_absolute():
        mapped = (root / candidate).resolve()
        try:
            return mapped.relative_to(root.resolve()).as_posix(), True
        except ValueError:
            return text, False
    if is_relative_to(candidate, root):
        return candidate.resolve().relative_to(root.resolve()).as_posix(), True
    if text == f"/{root.name}" or text.endswith(f"/{root.name}"):
        return ".", True
    marker = f"/{root.name}/"
    if marker in text:
        suffix = text.split(marker, 1)[1]
        if (root / suffix).exists():
            return suffix, True
    return text, False


def normalize_paths(value: Any, root: Path) -> Any:
    if isinstance(value, str):
        relative, inside = package_relative(value, root)
        return relative if inside else value
    if isinstance(value, dict):
        return {key: normalize_paths(item, root) for key, item in value.items()}
    if isinstance(value, list):
        return [normalize_paths(item, root) for item in value]
    return value


def run_capture(command: list[str], timeout: float = 8.0) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            command,
            capture_output=True,
            text=True,
            timeout=timeout,
        )
        output = (proc.stdout or "") + (proc.stderr or "")
        return proc.returncode, output
    except (OSError, subprocess.TimeoutExpired):
        return 127, ""


def first_line_version(command: list[str]) -> str | None:
    code, output = run_capture(command, timeout=5.0)
    if code != 0 and not output.strip():
        return None
    lines = [line.strip() for line in output.splitlines() if line.strip()]
    return lines[0][:240] if lines else None


def os_pretty_name() -> str | None:
    release = Path("/etc/os-release")
    if not release.is_file():
        return None
    for line in release.read_text(errors="replace").splitlines():
        if line.startswith("PRETTY_NAME="):
            return line.split("=", 1)[1].strip().strip('"')
    return None


def current_host_info() -> dict[str, Any]:
    environment = os.environ
    tools = {
        "gcc": first_line_version(["gcc", "--version"]),
        "g++": first_line_version(["g++", "--version"]),
        "verilator": first_line_version(["verilator", "--version"]),
        "make": first_line_version(["make", "--version"]),
        "cmake": first_line_version(["cmake", "--version"]),
        "riscv64-unknown-elf-gcc": first_line_version(["riscv64-unknown-elf-gcc", "--version"]),
        "riscv64-unknown-elf-objdump": first_line_version(
            ["riscv64-unknown-elf-objdump", "--version"]
        ),
        "objdump": first_line_version(["objdump", "--version"]),
        "git": first_line_version(["git", "--version"]),
        "spike": first_line_version(["spike", "--version"]),
        "python3": platform.python_version(),
    }
    return {
        "os": os_pretty_name() or platform.system(),
        "platform": platform.platform(),
        "kernel": platform.release(),
        "machine": platform.machine(),
        "python": platform.python_version(),
        "uid": os.getuid() if hasattr(os, "getuid") else None,
        "hostname": platform.node(),
        "tools": tools,
        "relevant_env": {
            key: environment[key]
            for key in (
                "LD_LIBRARY_PATH",
                "NOOP_HOME",
                "NEMU_HOME",
                "RISCV",
                "RISCV_TOOLCHAIN",
            )
            if key in environment
        },
    }


def detect_issue_id(root: Path, issue: Any) -> int | None:
    match = re.fullmatch(r"issue-(\d+)", root.name)
    if match:
        return int(match.group(1))
    if isinstance(issue, dict):
        number = issue.get("number") or (issue.get("metadata") or {}).get("number")
        if number is not None:
            try:
                return int(number)
            except (TypeError, ValueError):
                pass
    return None


def detect_title(root: Path, issue: Any) -> str:
    if isinstance(issue, dict):
        title = issue.get("title") or (issue.get("metadata") or {}).get("title")
        if title:
            return str(title)
    return root.name


def reference_summary(reference: Any) -> str | None:
    if isinstance(reference, str):
        return reference
    if not isinstance(reference, dict):
        return None
    if reference.get("model"):
        return str(reference["model"])
    models = []
    for key in ("nemu", "spike", "selfcheck", "both"):
        value = reference.get(key)
        if isinstance(value, dict) and value.get("model"):
            models.append(str(value["model"]))
        elif value:
            models.append(key)
    return ",".join(dict.fromkeys(models)) if models else None


def iter_files(root: Path) -> list[tuple[str, Path]]:
    files = []
    for path in root.rglob("*"):
        if path.is_file():
            relative = path.relative_to(root).as_posix()
            files.append((relative, path))
    files.sort(key=lambda item: item[0])
    return files


def infer_role(relative: str) -> str:
    if relative == "README.md":
        return "delivery_readme"
    if relative == "manifest.json":
        return "manifest"
    if relative == "SHA256SUMS":
        return "checksums"
    if relative.startswith("case/issue."):
        return "issue_metadata"
    if relative.startswith("case/comments."):
        return "issue_comments"
    if relative.startswith("case/attachments/"):
        return "original_attachment"
    if relative == "case/programs/programs.json":
        return "program_index"
    if relative.startswith("case/programs/bin/"):
        return "program_binary"
    if relative.startswith("case/programs/elf/"):
        return "program_elf"
    if relative.startswith("case/programs/disasm/"):
        return "program_disasm"
    if relative.startswith("case/programs/src/"):
        return "program_source"
    if relative.startswith("artifacts/emulator/") or relative.startswith("run/emulator/"):
        return "emulator_artifact"
    if relative.startswith("artifacts/references/") or relative.startswith("run/references/"):
        return "reference_artifact"
    if relative == "run/result.json":
        return "run_result"
    if relative == "run/version.json":
        return "run_version"
    if relative.startswith("run/runs/"):
        return "run_record"
    if is_full_wave_relative(relative):
        return "waveform_full"
    if relative.startswith("run/wave/"):
        return "waveform"
    if relative == "report/run_report.md":
        return "run_report"
    if relative == "report/repro_lesson.md":
        return "reproduction_lesson"
    if relative.startswith("report/spec_analysis"):
        return "spec_analysis"
    if relative.startswith("report/wave_analysis"):
        return "wave_analysis"
    if relative.startswith("environment/"):
        return "environment"
    if relative.startswith("validation/"):
        return "validation"
    return "other"


def normalize_origin(origin: str) -> str:
    lowered = origin.lower()
    if "construct" in lowered:
        return "reconstructed"
    if "recover" in lowered:
        return "recovered"
    if "attach" in lowered or "original" in lowered:
        return "original"
    return origin or "unspecified"


def collect_program_origins(root: Path, programs: Any) -> dict[str, str]:
    origins: dict[str, str] = {}
    if not isinstance(programs, dict):
        return origins
    entries = programs.get("programs")
    if not isinstance(entries, list):
        return origins
    for entry in entries:
        if not isinstance(entry, dict):
            continue
        origin = normalize_origin(str(entry.get("origin") or ""))
        for key in ("binary", "elf", "disasm", "source", "assembly"):
            value = entry.get(key)
            if not isinstance(value, str) or not value:
                continue
            relative, inside = package_relative(value, root)
            if inside and relative:
                origins[relative] = origin
    return origins


def infer_provenance(relative: str, program_origins: dict[str, str]) -> str:
    if relative in program_origins:
        return program_origins[relative]
    if (
        relative.startswith("case/issue")
        or relative.startswith("case/comments")
        or relative.startswith("case/attachments/")
    ):
        return "original"
    if relative.startswith("case/programs/"):
        return "unspecified"
    if relative.startswith("artifacts/"):
        return "packaged_artifact"
    if relative.startswith("run/"):
        return "runtime_artifact"
    if relative.startswith("report/"):
        return "derived"
    if relative.startswith("environment/") or relative.startswith("validation/"):
        return "generated"
    if relative == "README.md":
        return "generated"
    return "unspecified"


def build_versions_payload(root: Path, issue: Any, result: Any, version: Any) -> dict[str, Any]:
    result = result if isinstance(result, dict) else {}
    version = version if isinstance(version, dict) else {}
    emulator = version.get("emulator") or result.get("emulator") or {}
    if not isinstance(emulator, dict):
        emulator = {}
    reference = result.get("reference") or version.get("reference") or {}
    source = version.get("source") or {}
    build_section: dict[str, Any] = {}
    for key in ("built_at", "build_log", "build_log_evidence", "config_evidence_file"):
        if key in emulator:
            build_section[key] = emulator[key]
    timeline = []
    if emulator.get("built_at"):
        timeline.append(
            {
                "event": "emulator_built",
                "at": emulator.get("built_at"),
                "source": "run/version.json",
            }
        )
    timeline.append(
        {
            "event": "package_metadata_generated",
            "at": now_iso(),
            "source": "environment/versions.json",
        }
    )
    notes = []
    recorded_toolchain = None
    for candidate in (
        version.get("toolchain"),
        version.get("build", {}).get("toolchain") if isinstance(version.get("build"), dict) else None,
        emulator.get("toolchain"),
    ):
        if candidate:
            recorded_toolchain = candidate
            break
    if not recorded_toolchain:
        notes.append(
            "Run-time toolchain versions were not recorded in run/version.json; "
            "current_host reflects packaging-time tools only."
        )
    if not issue:
        notes.append("case/issue.json was unavailable when generating environment metadata.")
    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at": now_iso(),
        "issue_id": detect_issue_id(root, issue),
        "title": detect_title(root, issue),
        "recorded_run": {
            "rtl": {
                "commit": version.get("commit") or result.get("commit"),
                "short_commit": version.get("short_commit") or result.get("short_commit"),
                "source": normalize_paths(source, root),
                "commit_evidence": result.get("commit_evidence") or version.get("evidence"),
            },
            "emulator": normalize_paths(emulator, root),
            "reference": normalize_paths(reference, root),
            "build": normalize_paths(build_section, root),
            "result": {
                "verdict": result.get("verdict"),
                "reproduced": result.get("reproduced"),
                "is_rtl_bug": result.get("is_rtl_bug"),
                "rtl_bug_reason": result.get("rtl_bug_reason"),
                "deliver": result.get("deliver"),
                "deterministic_verdict": result.get("deterministic_verdict"),
                "evidence": result.get("evidence"),
                "warnings": result.get("warnings") or [],
            },
            "recorded_toolchain": recorded_toolchain,
        },
        "current_host": current_host_info(),
        "timeline": timeline,
        "notes": notes,
    }


def is_elf(path: Path) -> bool:
    try:
        with path.open("rb") as handle:
            return handle.read(4) == b"\x7fELF"
    except OSError:
        return False


def inspect_elf(path: Path, root: Path) -> dict[str, Any]:
    relative = path.relative_to(root).as_posix()
    code, file_output = run_capture(["file", "-b", str(path)])
    file_description = file_output.strip() if code == 0 else None
    ldd_code, ldd_output = run_capture(["ldd", str(path)])
    linkage = "unknown"
    libraries: list[str] = []
    resolved_libraries: list[str] = []
    missing_libraries: list[str] = []
    for raw_line in ldd_output.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        lowered = line.lower()
        if "not a dynamic executable" in lowered or "statically linked" in lowered:
            linkage = "static"
            continue
        if "=>" in line:
            library, rhs = line.split("=>", 1)
            library = library.strip()
            rhs = rhs.strip()
            libraries.append(library)
            if "not found" in rhs.lower():
                missing_libraries.append(library)
                linkage = "dynamic"
            else:
                resolved_libraries.append(library)
                linkage = "dynamic"
            continue
        if line.startswith("/") and "ld-linux" in line:
            linkage = "dynamic"
            resolved_libraries.append(line)
    if file_description:
        lowered = file_description.lower()
        if "statically linked" in lowered:
            linkage = "static"
        elif "dynamically linked" in lowered and linkage == "unknown":
            linkage = "dynamic"
    return {
        "path": relative,
        "sha256": sha256_file(path),
        "bytes": path.stat().st_size,
        "file": file_description,
        "linkage": linkage,
        "ldd_exit_code": ldd_code,
        "libraries": sorted(dict.fromkeys(libraries)),
        "resolved_libraries": sorted(dict.fromkeys(resolved_libraries)),
        "missing_libraries": sorted(dict.fromkeys(missing_libraries)),
    }


def collect_elf_candidates(root: Path) -> list[Path]:
    directory_candidates = [
        root / "artifacts",
        root / "run" / "emulator",
        root / "run" / "references",
        root / "run" / "host-shim",
    ]
    seen: set[Path] = set()
    found: list[Path] = []
    for directory in directory_candidates:
        if not directory.is_dir():
            continue
        for path in sorted(directory.rglob("*")):
            if not path.is_file():
                continue
            resolved = path.resolve()
            if resolved in seen:
                continue
            if is_elf(path):
                seen.add(resolved)
                found.append(path)
    return found


def walk_path_values(value: Any, prefix: str = "") -> Iterable[tuple[str, str]]:
    if isinstance(value, dict):
        for key, item in value.items():
            child_prefix = f"{prefix}.{key}" if prefix else str(key)
            yield from walk_path_values(item, child_prefix)
    elif isinstance(value, list):
        for index, item in enumerate(value):
            yield from walk_path_values(item, f"{prefix}[{index}]")
    elif isinstance(value, str):
        leaf = prefix.split(".")[-1].split("[")[0]
        if leaf in PATH_KEYS and value.strip():
            if leaf == "source" and (
                prefix.endswith("commit_evidence.source")
                or prefix.endswith("evidence.source")
                or prefix.endswith("emulator.source")
                or prefix.endswith("emu.source")
            ):
                return
            yield prefix, value


def classify_reference_kind(key: str, value: str) -> str:
    lowered = f"{key} {value}".lower()
    if "emulator" in lowered:
        return "emulator"
    if "reference" in lowered or "ready-nemu" in lowered or "ready-spike" in lowered:
        return "reference"
    if any(token in lowered for token in (".bin", ".elf", ".disasm", ".s", "/programs/")):
        if "/programs/" in lowered or leaf_name(key) in {"binary", "elf", "disasm", "source", "assembly"}:
            return "program"
    if "build_log" in lowered or "config_evidence" in lowered:
        return "build_evidence"
    if leaf_name(key) in {"folder", "case", "run", "report_dir", "report", "report_path"}:
        return "layout"
    return "other"


def leaf_name(key: str) -> str:
    return key.split(".")[-1].split("[")[0]


def collect_referenced_paths(root: Path, datasets: dict[str, Any]) -> list[dict[str, Any]]:
    results = []
    for source_file, payload in datasets.items():
        for key, raw_value in walk_path_values(payload):
            if "candidates" in key or "attempts" in key:
                continue
            if not raw_value.startswith("/") and "/" not in raw_value:
                if not (root / raw_value).exists():
                    continue
            relative, inside = package_relative(raw_value, root)
            if relative is None:
                continue
            if is_full_wave_relative(relative) or "/run/wave_full/" in raw_value:
                continue
            exists = (root / relative).exists() if inside else Path(relative).exists()
            kind = classify_reference_kind(key, raw_value)
            results.append(
                {
                    "source_file": source_file,
                    "key": key,
                    "value": relative if inside else raw_value,
                    "inside_package": inside,
                    "exists": exists,
                    "kind": kind,
                }
            )
    return results


SYSTEM_COMMAND_PREFIXES = ("/usr/bin/", "/bin/", "/usr/local/bin/", "/lib/", "/lib64/")
SYSTEM_COMMAND_PATHS = {"/usr/bin/env", "/bin/env", "/dev/null"}


def _portable_command_tokens(
    tokens: list[str], root: Path
) -> tuple[list[str], list[str]]:
    relative_tokens: list[str] = []
    external_tokens: list[str] = []
    for token in tokens:
        if token in {"/usr/bin/env", "/bin/env", "env"}:
            relative_tokens.append(token)
            continue
        if token.startswith("--") and "=" in token:
            option, value = token.split("=", 1)
            mapped, inside = package_relative(value, root)
            if inside and mapped:
                relative_tokens.append(f"{option}={mapped}")
            elif value.startswith("/") and value not in SYSTEM_COMMAND_PATHS and not value.startswith(
                SYSTEM_COMMAND_PREFIXES
            ):
                relative_tokens.append(token)
                external_tokens.append(value)
            else:
                relative_tokens.append(token)
            continue
        if "=" in token and not token.startswith("-"):
            name, value = token.split("=", 1)
            mapped, inside = package_relative(value, root)
            if inside and mapped:
                relative_tokens.append(f"{name}={mapped}")
            elif value.startswith("/") and value not in SYSTEM_COMMAND_PATHS and not value.startswith(
                SYSTEM_COMMAND_PREFIXES
            ):
                relative_tokens.append(token)
                external_tokens.append(value)
            else:
                relative_tokens.append(token)
            continue
        mapped, inside = package_relative(token, root)
        if inside and mapped:
            relative_tokens.append(mapped)
        elif token.startswith("/") and token not in SYSTEM_COMMAND_PATHS and not token.startswith(
            SYSTEM_COMMAND_PREFIXES
        ):
            relative_tokens.append(token)
            external_tokens.append(token)
        else:
            relative_tokens.append(token)
    return relative_tokens, external_tokens


def discover_run_commands(root: Path, result: Any) -> list[dict[str, Any]]:
    commands: list[dict[str, Any]] = []
    runs_dir = root / "run" / "runs"
    if runs_dir.is_dir():
        for run_dir in sorted(path for path in runs_dir.iterdir() if path.is_dir()):
            command_file = run_dir / "command.json"
            raw = load_json(command_file)
            if not isinstance(raw, list):
                continue
            tokens = [str(item) for item in raw]
            relative_tokens, external_tokens = _portable_command_tokens(tokens, root)
            commands.append(
                {
                    "run": run_dir.name,
                    "source": command_file.relative_to(root).as_posix(),
                    "command": tokens,
                    "portable_command": relative_tokens,
                    "external_tokens": external_tokens,
                }
            )
    if commands:
        return commands

    run_entries = result.get("runs") if isinstance(result, dict) else None
    if isinstance(run_entries, list):
        for index, entry in enumerate(run_entries):
            if not isinstance(entry, dict):
                continue
            raw_command = entry.get("command")
            if not raw_command:
                continue
            if isinstance(raw_command, str):
                tokens = [raw_command]
            elif isinstance(raw_command, list):
                tokens = [str(item) for item in raw_command]
            else:
                continue
            log_value = entry.get("log")
            run_dir_name = Path(str(log_value)).parent.name if log_value else ""
            label = run_dir_name or entry.get("program") or f"run-{index}"
            if not run_dir_name and entry.get("model"):
                label = f"{label}-{entry.get('model')}"
            relative_tokens, external_tokens = _portable_command_tokens(tokens, root)
            commands.append(
                {
                    "run": label,
                    "source": "run/result.json",
                    "command": tokens,
                    "portable_command": relative_tokens,
                    "external_tokens": external_tokens,
                }
            )
    return commands


def scan_absolute_paths(root: Path) -> dict[str, Any]:
    scanned = 0
    occurrences: list[dict[str, Any]] = []
    for relative, path in iter_files(root):
        if is_full_wave_relative(relative):
            continue
        if not relative.endswith((".md", ".json")):
            continue
        if relative.startswith(("environment/", "validation/")):
            continue
        if relative in {"SHA256SUMS"}:
            continue
        try:
            text = path.read_text(errors="replace")
        except OSError:
            continue
        scanned += 1
        matches = find_private_absolute_paths(text)
        if not matches:
            continue
        occurrences.append(
            {
                "file": relative,
                "count": len(matches),
                "samples": sorted(set(matches))[:5],
            }
        )
    return {"files_scanned": scanned, "occurrences": occurrences}


def build_dependencies_payload(
    root: Path,
    versions: dict[str, Any],
    result: Any,
    version: Any,
    programs: Any,
) -> dict[str, Any]:
    binaries = [inspect_elf(path, root) for path in collect_elf_candidates(root)]
    library_map: dict[str, dict[str, Any]] = {}
    for binary in binaries:
        for library in binary.get("libraries", []):
            entry = library_map.setdefault(
                library,
                {"used_by": [], "resolved": True},
            )
            entry["used_by"].append(binary["path"])
            if library in binary.get("missing_libraries", []):
                entry["resolved"] = False
    referenced = collect_referenced_paths(
        root,
        {
            "run/result.json": result or {},
            "run/version.json": version or {},
            "case/programs/programs.json": programs or {},
        },
    )
    external_paths = []
    for item in referenced:
        if item["inside_package"]:
            continue
        # The source repository is provenance, not a runtime dependency.
        if item["key"].endswith("source.repository"):
            classification = "provenance"
        elif item["kind"] in {"emulator", "reference", "program"}:
            classification = "runtime_dependency"
        else:
            classification = "recorded_path"
        external_paths.append(
            {
                "path": item["value"],
                "source_file": item["source_file"],
                "key": item["key"],
                "kind": item["kind"],
                "classification": classification,
                "exists": item["exists"],
            }
        )
    recorded_toolchain = versions.get("recorded_run", {}).get("recorded_toolchain")
    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at": now_iso(),
        "issue_id": versions.get("issue_id"),
        "binaries": binaries,
        "shared_libraries": [
            {
                "name": name,
                "resolved": details["resolved"],
                "used_by": sorted(details["used_by"]),
            }
            for name, details in sorted(library_map.items())
        ],
        "toolchain": {
            "recorded": recorded_toolchain,
            "current": versions.get("current_host", {}).get("tools", {}),
        },
        "external_paths": external_paths,
        "environment_requirements": {
            "architecture": versions.get("current_host", {}).get("machine"),
            "dynamic_loader": "ELF dependencies are listed per binary above; use ldd on the target host before running.",
        },
        "notes": [
            "Binaries were inspected with file and ldd at packaging time; system libraries are not copied into the package."
        ],
    }


def build_portability_payload(
    root: Path,
    issue: Any,
    result: Any,
    version: Any,
    programs: Any,
    dependencies: dict[str, Any],
) -> dict[str, Any]:
    errors: list[str] = []
    warnings: list[str] = []
    result_dict = result if isinstance(result, dict) else {}
    referenced = collect_referenced_paths(
        root,
        {
            "run/result.json": result_dict,
            "run/version.json": version or {},
            "case/programs/programs.json": programs or {},
        },
    )
    missing_internal = []
    external_runtime = []
    missing_external = []
    for item in referenced:
        if item["inside_package"]:
            if not item["exists"]:
                missing_internal.append(item)
        else:
            if item["key"].endswith("source.repository"):
                continue
            if item["exists"]:
                if item["kind"] in {"emulator", "reference", "program"}:
                    external_runtime.append(item)
            else:
                if item["kind"] in {"emulator", "reference", "program"}:
                    missing_external.append(item)

    emulator_entries = [item for item in referenced if item["kind"] == "emulator" and item["key"].endswith("emulator.path")]
    emulator_in_package = bool(emulator_entries) and all(
        item["inside_package"] and item["exists"] for item in emulator_entries
    )
    reference_entries = [
        item for item in referenced if item["kind"] == "reference" and not item["key"].endswith("model")
    ]
    references_required = bool(reference_entries)
    references_in_package = (
        all(item["inside_package"] and item["exists"] for item in reference_entries)
        if reference_entries
        else True
    )
    deliver = result_dict.get("deliver") is True

    if missing_internal:
        for item in missing_internal:
            errors.append(
                f"{item['source_file']}:{item['key']} points inside package but is missing: {item['value']}"
            )
    if emulator_entries:
        if not emulator_in_package:
            message = (
                "emulator binary is not contained in the package; package it under artifacts/emulator/ "
                "and update run/version.json and run/result.json"
            )
            if deliver:
                errors.append(message)
            else:
                warnings.append(message)
    elif deliver:
        errors.append("deliver=true but run/result.json and run/version.json have no emulator.path record")
    if external_runtime:
        for item in external_runtime:
            message = (
                f"{item['source_file']}:{item['key']} depends on path outside package: {item['value']}"
            )
            if deliver:
                errors.append(message)
            else:
                warnings.append(message)
    if missing_external:
        for item in missing_external:
            message = (
                f"{item['source_file']}:{item['key']} references missing external path: {item['value']}"
            )
            warnings.append(message)
    if references_required and not references_in_package:
        message = "required reference model library is not contained in the package; package it under artifacts/references/"
        if deliver:
            errors.append(message)
        else:
            warnings.append(message)

    absolute_scan = scan_absolute_paths(root)
    for occurrence in absolute_scan["occurrences"]:
        file_name = occurrence["file"]
        message = f"{file_name} contains {occurrence['count']} absolute developer path occurrence(s)"
        if file_name in DELIVERY_DOC_PATHS or file_name.startswith("report/"):
            if deliver:
                errors.append(message)
            else:
                warnings.append(message)
        elif file_name.startswith("run/"):
            warnings.append(message + " (historical run record)")
        else:
            warnings.append(message)

    commands = discover_run_commands(root, result_dict)
    for item in commands:
        if item["external_tokens"]:
            message = f"run command for {item['run']} contains external absolute path(s)"
            if deliver:
                warnings.append(message)
            else:
                warnings.append(message)

    self_contained = (
        emulator_in_package
        and references_in_package
        and not missing_internal
        and not external_runtime
    )
    status = "fail" if errors else ("warn" if warnings else "pass")
    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at": now_iso(),
        "issue_id": detect_issue_id(root, issue),
        "status": status,
        "deliver": deliver,
        "self_contained": self_contained,
        "emulator_in_package": emulator_in_package,
        "references_required": references_required,
        "references_in_package": references_in_package,
        "missing_internal_references": missing_internal,
        "external_runtime_dependencies": external_runtime,
        "missing_external_references": missing_external,
        "absolute_path_scan": absolute_scan,
        "portable_commands": commands,
        "dynamic_dependency_summary": {
            "binaries": len(dependencies.get("binaries", [])),
            "shared_libraries": [item["name"] for item in dependencies.get("shared_libraries", [])],
            "missing_libraries": sorted(
                {
                    library
                    for binary in dependencies.get("binaries", [])
                    for library in binary.get("missing_libraries", [])
                }
            ),
        },
        "errors": dedupe(errors),
        "warnings": dedupe(warnings),
    }


def dedupe(items: Iterable[str]) -> list[str]:
    seen: set[str] = set()
    output = []
    for item in items:
        if item not in seen:
            seen.add(item)
            output.append(item)
    return output


def reproduce_stub(issue_id: int | None) -> dict[str, Any]:
    return {
        "schema_version": SCHEMA_VERSION,
        "issue_id": issue_id,
        "status": "not_run",
        "environment": "not_run",
        "checked_at": None,
        "commands": [],
        "observed": {},
        "comparison": {},
        "notes": ["Independent clean-environment reproduction has not been performed yet."],
    }


def build_manifest_payload(
    root: Path,
    issue: Any,
    result: Any,
    version: Any,
    programs: Any,
) -> dict[str, Any]:
    result_dict = result if isinstance(result, dict) else {}
    version_dict = version if isinstance(version, dict) else {}
    emulator = version_dict.get("emulator") or result_dict.get("emulator") or {}
    if not isinstance(emulator, dict):
        emulator = {}
    program_origins = collect_program_origins(root, programs)
    files = []
    for relative, path in iter_files(root):
        if is_manifest_excluded(relative):
            continue
        files.append(
            {
                "path": relative,
                "role": infer_role(relative),
                "provenance": infer_provenance(relative, program_origins),
                "bytes": path.stat().st_size,
                "sha256": sha256_file(path),
            }
        )
    emulator_path = emulator.get("path")
    emulator_entry = None
    if isinstance(emulator_path, str):
        emulator_relative, inside = package_relative(emulator_path, root)
        if inside:
            emulator_entry = emulator_relative
    wave_manifest_payload = load_json(root / "run" / "wave" / "wave_manifest.json", {})
    wave_window = None
    if isinstance(wave_manifest_payload, dict):
        windows = wave_manifest_payload.get("window_waveforms")
        if isinstance(windows, list) and windows and isinstance(windows[0], dict):
            candidate = windows[0].get("path")
            if isinstance(candidate, str) and (root / candidate).is_file():
                wave_window = candidate
    entrypoints = {
        "readme": "README.md" if (root / "README.md").is_file() else None,
        "run_report": "report/run_report.md" if (root / "report" / "run_report.md").is_file() else None,
        "run_result": "run/result.json" if (root / "run" / "result.json").is_file() else None,
        "run_version": "run/version.json" if (root / "run" / "version.json").is_file() else None,
        "programs": "case/programs/programs.json"
        if (root / "case" / "programs" / "programs.json").is_file()
        else None,
        "emulator": emulator_entry,
        "artifacts_emulator_dir": "artifacts/emulator"
        if (root / "artifacts" / "emulator").is_dir()
        else None,
        "artifacts_references_dir": "artifacts/references"
        if (root / "artifacts" / "references").is_dir()
        else None,
        "spec_analysis_report": "report/spec_analysis_report.md"
        if (root / "report" / "spec_analysis_report.md").is_file()
        else None,
        "spec_analysis": "report/spec_analysis.json"
        if (root / "report" / "spec_analysis.json").is_file()
        else None,
        "wave_manifest": "run/wave/wave_manifest.json"
        if (root / "run" / "wave" / "wave_manifest.json").is_file()
        else None,
        "wave_analysis_report": "report/wave_analysis_report.md"
        if (root / "report" / "wave_analysis_report.md").is_file()
        else None,
        "wave_analysis": "report/wave_analysis.json"
        if (root / "report" / "wave_analysis.json").is_file()
        else None,
        "wave_window": wave_window,
        "environment_versions": "environment/versions.json",
        "environment_dependencies": "environment/dependencies.json",
        "validation_integrity": "validation/integrity.json",
        "validation_portability": "validation/portability.json",
        "validation_reproduce": "validation/reproduce.json",
    }
    return {
        "schema_version": SCHEMA_VERSION,
        "package_type": "xs-repro-delivery",
        "generated_at": now_iso(),
        "generator": "xs-repro/scripts/build_delivery_package.py",
        "issue_id": detect_issue_id(root, issue),
        "title": detect_title(root, issue),
        "verdict": result_dict.get("verdict"),
        "reproduced": result_dict.get("reproduced"),
        "is_rtl_bug": result_dict.get("is_rtl_bug"),
        "deliver": result_dict.get("deliver"),
        "rtl_commit": result_dict.get("commit") or version_dict.get("commit"),
        "config": emulator.get("observed_config") or emulator.get("config") or emulator.get("required_config"),
        "num_cores": emulator.get("observed_cores") or emulator.get("required_cores"),
        "reference": reference_summary(result_dict.get("reference") or version_dict.get("reference")),
        "entrypoints": entrypoints,
        "files": files,
        "excluded_from_manifest": sorted(MANIFEST_EXCLUDES)
        + ["run/wave_full/**"],
    }


def build_sha256sums(root: Path) -> dict[str, str]:
    entries = {}
    for relative, path in iter_files(root):
        if is_sums_excluded(relative):
            continue
        entries[relative] = sha256_file(path)
    lines = [f"{entries[relative]}  {relative}" for relative in sorted(entries)]
    (root / "SHA256SUMS").write_text("\n".join(lines) + "\n")
    return entries


def parse_sha256sums(path: Path) -> tuple[dict[str, str], list[str]]:
    entries: dict[str, str] = {}
    errors: list[str] = []
    if not path.is_file():
        return entries, [f"missing file: {path.name}"]
    for line_number, raw_line in enumerate(path.read_text(errors="replace").splitlines(), 1):
        line = raw_line.rstrip("\n")
        if not line.strip():
            continue
        if line.startswith("#"):
            continue
        match = re.match(r"^([0-9a-fA-F]{64})\s[\s*](.+)$", line)
        if not match:
            errors.append(f"SHA256SUMS:{line_number}: invalid format")
            continue
        digest, relative = match.group(1).lower(), match.group(2)
        if relative.startswith("/") or relative.startswith("../") or "/../" in relative:
            errors.append(f"SHA256SUMS:{line_number}: path must stay inside package: {relative}")
            continue
        entries[relative] = digest
    return entries, errors


def verify_manifest_and_sums(root: Path) -> tuple[dict[str, Any], list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    manifest_path = root / "manifest.json"
    sums_path = root / "SHA256SUMS"
    manifest = load_json(manifest_path)
    if not isinstance(manifest, dict):
        return {}, ["manifest.json is missing or invalid JSON"], warnings
    for field in ("schema_version", "package_type", "issue_id", "files", "entrypoints"):
        if field not in manifest:
            errors.append(f"manifest.json missing required field: {field}")
    manifest_files = manifest.get("files")
    if not isinstance(manifest_files, list):
        errors.append("manifest.json:files must be a list")
        manifest_files = []
    manifest_entries: dict[str, dict[str, Any]] = {}
    for index, entry in enumerate(manifest_files):
        if not isinstance(entry, dict):
            errors.append(f"manifest.json:files[{index}] is not an object")
            continue
        relative = entry.get("path")
        if not isinstance(relative, str) or not relative:
            errors.append(f"manifest.json:files[{index}] missing path")
            continue
        if relative.startswith("/") or relative.startswith("../") or "/../" in relative:
            errors.append(f"manifest.json:files[{index}] path must be package-relative: {relative}")
            continue
        if is_full_wave_relative(relative):
            errors.append(f"manifest.json must not list full waveform: {relative}")
            continue
        if relative in manifest_entries:
            errors.append(f"manifest.json: duplicate path {relative}")
            continue
        manifest_entries[relative] = entry
        path = root / relative
        if not path.is_file():
            errors.append(f"manifest.json lists missing file: {relative}")
            continue
        expected_sha = str(entry.get("sha256") or "").lower()
        if not expected_sha:
            errors.append(f"manifest.json:{relative} missing sha256")
            continue
        actual_sha = sha256_file(path)
        if actual_sha != expected_sha:
            errors.append(f"manifest.json:{relative} sha256 mismatch")
        expected_bytes = entry.get("bytes")
        if expected_bytes is not None and int(expected_bytes) != path.stat().st_size:
            errors.append(f"manifest.json:{relative} byte size mismatch")

    disk_payload = {
        relative
        for relative, _ in iter_files(root)
        if not is_manifest_excluded(relative)
    }
    for relative in sorted(disk_payload - set(manifest_entries)):
        errors.append(f"file not listed in manifest.json: {relative}")
    for relative in sorted(set(manifest_entries) - disk_payload):
        errors.append(f"manifest.json lists file not present as payload: {relative}")

    sums_entries, sums_errors = parse_sha256sums(sums_path)
    errors.extend(sums_errors)
    disk_sums = {
        relative
        for relative, _ in iter_files(root)
        if not is_sums_excluded(relative)
    }
    for relative in sorted(disk_sums - set(sums_entries)):
        errors.append(f"file not listed in SHA256SUMS: {relative}")
    for relative in sorted(set(sums_entries) - disk_sums):
        errors.append(f"SHA256SUMS lists missing file: {relative}")
    for relative, expected_sha in sorted(sums_entries.items()):
        if is_full_wave_relative(relative):
            errors.append(f"SHA256SUMS must not list full waveform: {relative}")
            continue
        path = root / relative
        if not path.is_file():
            continue
        actual_sha = sha256_file(path)
        if actual_sha != expected_sha:
            errors.append(f"SHA256SUMS:{relative} mismatch")

    summary = {
        "manifest_file_count": len(manifest_entries),
        "sha256sums_entry_count": len(sums_entries),
    }
    return summary, errors, warnings


def validate_optional_analyses(root: Path) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    is_deliver = root.parent.name == "deliver"
    result = load_json(root / "run" / "result.json", {})
    if not isinstance(result, dict):
        result = {}
    policy_active = False

    def safe_relative(value: object) -> str | None:
        if not isinstance(value, str) or not value.strip():
            return None
        text = value.strip().replace("\\", "/")
        path = Path(text)
        if path.is_absolute() or text.startswith("../") or "/../" in text:
            return None
        return text

    def check_wave_entry(
        entry: object,
        label: str,
        expected_prefix: str,
        allow_full_wave: bool,
        require_exists: bool = True,
    ) -> None:
        if not isinstance(entry, dict):
            errors.append(f"{label} must be an object")
            return
        relative = safe_relative(entry.get("path"))
        if relative is None:
            errors.append(f"{label} missing or unsafe path")
            return
        if not relative.startswith(expected_prefix):
            errors.append(f"{label} path must start with {expected_prefix}: {relative}")
        if allow_full_wave and not is_full_wave_relative(relative):
            errors.append(f"{label} must reference run/wave_full: {relative}")
        if not allow_full_wave and is_full_wave_relative(relative):
            errors.append(f"{label} must not reference run/wave_full: {relative}")
        if "bytes" not in entry or "sha256" not in entry:
            errors.append(f"{label} missing bytes or sha256")
        if allow_full_wave and entry.get("complete") is not True:
            errors.append(f"{label} full waveform is not marked complete")
        if entry.get("purged") is True:
            if not allow_full_wave:
                errors.append(f"{label} only full waveform entries may be marked purged")
                return
            expected_bytes = entry.get("bytes")
            if not isinstance(expected_bytes, int) or expected_bytes <= 0:
                errors.append(f"{label} purged full waveform must retain positive bytes metadata")
            expected_sha = entry.get("sha256")
            if not isinstance(expected_sha, str) or not SHA256_RE.match(expected_sha.strip().lower()):
                errors.append(f"{label} purged full waveform must retain valid sha256 metadata")
            for field in ("purged_at", "purge_reason"):
                if not isinstance(entry.get(field), str) or not entry.get(field).strip():
                    errors.append(f"{label} purged full waveform missing {field}")
            if (root / relative).is_file():
                errors.append(f"{label} is marked purged but file still exists: {relative}")
            return
        path = root / relative
        if not path.is_file():
            if require_exists:
                errors.append(f"{label} file is missing: {relative}")
            return
        if entry.get("bytes") is not None:
            try:
                if int(entry.get("bytes")) != path.stat().st_size:
                    errors.append(f"{label} byte size mismatch: {relative}")
            except (TypeError, ValueError):
                errors.append(f"{label} has invalid bytes")
        expected_sha = entry.get("sha256")
        if expected_sha and sha256_file(path) != str(expected_sha).lower():
            errors.append(f"{label} sha256 mismatch: {relative}")

    wave_dir = root / "run" / "wave"
    full_dir = root / "run" / "wave_full"
    policy_declared = (
        isinstance(result.get("wave_policy_version"), int)
        and result.get("wave_policy_version", 0) >= WAVE_POLICY_VERSION
    )
    if not policy_declared:
        runs_dir = root / "run" / "runs"
        if runs_dir.is_dir():
            for run_dir in sorted(runs_dir.iterdir()):
                run_result = load_json(run_dir / "result.json", {})
                if (
                    isinstance(run_result, dict)
                    and isinstance(run_result.get("wave_policy_version"), int)
                    and run_result.get("wave_policy_version", 0) >= WAVE_POLICY_VERSION
                ):
                    policy_declared = True
                    break
    if full_dir.is_dir():
        policy_declared = True
    if isinstance(result.get("wave"), dict) and result["wave"].get("purged") is True:
        policy_declared = True
    mandatory_wave = (
        policy_declared
        and result.get("reproduced") is True
        and result.get("is_rtl_bug") is True
    )
    if is_deliver and full_dir.is_dir() and any(path.is_file() for path in full_dir.rglob("*")):
        errors.append("deliver package must not contain run/wave_full/**")
    if wave_dir.is_dir():
        wave_files = [
            path
            for path in wave_dir.rglob("*")
            if path.is_file() and path.name != "wave_manifest.json"
        ]
        if wave_files and not (wave_dir / "wave_manifest.json").is_file():
            errors.append("run/wave contains files but run/wave/wave_manifest.json is missing")
        manifest_path = wave_dir / "wave_manifest.json"
        if manifest_path.is_file():
            payload = load_json(manifest_path)
            if not isinstance(payload, dict):
                errors.append("run/wave/wave_manifest.json is invalid JSON")
            else:
                for field in ("schema_version", "issue_id", "status", "files", "captures"):
                    if field not in payload:
                        errors.append(f"run/wave/wave_manifest.json missing {field}")
                new_manifest = (
                    (
                        isinstance(payload.get("wave_policy_version"), int)
                        and payload.get("wave_policy_version", 0) >= WAVE_POLICY_VERSION
                    )
                    or (
                        isinstance(payload.get("schema_version"), int)
                        and payload.get("schema_version", 0) >= 2
                    )
                )
                if new_manifest:
                    policy_active = True
                    for field in ("wave_policy_version", "full_waveforms", "window_waveforms"):
                        if field not in payload:
                            errors.append(f"run/wave/wave_manifest.json missing {field}")
                    files = payload.get("files")
                    if not isinstance(files, list) or not files:
                        errors.append(
                            "run/wave/wave_manifest.json:files must be a non-empty list"
                        )
                    else:
                        for index, entry in enumerate(files):
                            check_wave_entry(
                                entry,
                                f"run/wave/wave_manifest.json:files[{index}]",
                                WINDOW_WAVE_PREFIX,
                                False,
                            )
                    full_entries = payload.get("full_waveforms")
                    if not isinstance(full_entries, list) or not full_entries:
                        errors.append(
                            "run/wave/wave_manifest.json:full_waveforms must be a non-empty list"
                        )
                    else:
                        for index, entry in enumerate(full_entries):
                            check_wave_entry(
                                entry,
                                f"run/wave/wave_manifest.json:full_waveforms[{index}]",
                                FULL_WAVE_PREFIX,
                                True,
                                require_exists=full_dir.is_dir() or not is_deliver,
                            )
                    window_entries = payload.get("window_waveforms")
                    if not isinstance(window_entries, list) or not window_entries:
                        errors.append(
                            "run/wave/wave_manifest.json:window_waveforms must be a non-empty list"
                        )
                    else:
                        for index, entry in enumerate(window_entries):
                            check_wave_entry(
                                entry,
                                f"run/wave/wave_manifest.json:window_waveforms[{index}]",
                                WINDOW_WAVE_PREFIX,
                                False,
                            )
                    captures = payload.get("captures")
                    if not isinstance(captures, list) or not captures:
                        errors.append(
                            "run/wave/wave_manifest.json:captures must be a non-empty list"
                        )

    if mandatory_wave:
        policy_active = True
        if not (wave_dir / "wave_manifest.json").is_file():
            errors.append("missing required file: run/wave/wave_manifest.json")
        for relative in ("report/wave_analysis.json", "report/wave_analysis_report.md"):
            if not (root / relative).is_file():
                errors.append(f"missing required file: {relative}")

    pairs = [
        ("report/spec_analysis_report.md", "report/spec_analysis.json", "spec_analysis"),
        ("report/wave_analysis_report.md", "report/wave_analysis.json", "wave_analysis"),
    ]
    for report_rel, json_rel, kind in pairs:
        report_path = root / report_rel
        json_path = root / json_rel
        if report_path.is_file() and not json_path.is_file():
            errors.append(f"{report_rel} exists but {json_rel} is missing")
        if json_path.is_file() and not report_path.is_file():
            errors.append(f"{json_rel} exists but {report_rel} is missing")
        if json_path.is_file():
            payload = load_json(json_path)
            if not isinstance(payload, dict):
                errors.append(f"{json_rel} is invalid JSON")
                continue
            new_wave_report = kind == "wave_analysis" and (
                (
                    isinstance(payload.get("wave_policy_version"), int)
                    and payload.get("wave_policy_version", 0) >= WAVE_POLICY_VERSION
                )
                or (
                    isinstance(payload.get("schema_version"), int)
                    and payload.get("schema_version", 0) >= 2
                )
                or "bug_consistency" in payload
            )
            required = ["schema_version", "issue_id"]
            if kind == "spec_analysis":
                required.extend(["manual", "overall_verdict", "findings", "not_verified"])
            elif new_wave_report:
                required.extend(
                    [
                        "wave_policy_version",
                        "status",
                        "source_runs",
                        "covered",
                        "not_covered",
                        "findings",
                        "bug_consistency",
                        "full_waveforms",
                        "window_waveforms",
                    ]
                )
            else:
                required.extend(["status", "source_runs", "covered", "not_covered", "findings"])
            for field in required:
                if field not in payload:
                    errors.append(f"{json_rel} missing {field}")

            if new_wave_report:
                policy_active = True
                consistency = payload.get("bug_consistency")
                verdict = None
                if not isinstance(consistency, dict):
                    errors.append(f"{json_rel}:bug_consistency must be an object")
                else:
                    verdict_value = consistency.get("verdict")
                    if verdict_value not in ALLOWED_CONSISTENCY_VERDICTS:
                        errors.append(
                            f"{json_rel} invalid bug_consistency.verdict: {verdict_value!r}"
                        )
                    else:
                        verdict = str(verdict_value)
                    if consistency.get("confidence") not in ALLOWED_CONSISTENCY_CONFIDENCE:
                        errors.append(
                            f"{json_rel} invalid bug_consistency.confidence: "
                            f"{consistency.get('confidence')!r}"
                        )
                    checks = consistency.get("checks")
                    if not isinstance(checks, list) or not checks:
                        errors.append(
                            f"{json_rel}:bug_consistency.checks must be a non-empty list"
                        )
                    for field in ("contradictions", "unverified"):
                        if not isinstance(consistency.get(field), list):
                            errors.append(
                                f"{json_rel}:bug_consistency.{field} must be a list"
                            )

                if result.get("reproduced") is True and result.get("is_rtl_bug") is True:
                    if result.get("deliver") is True and verdict != "consistent":
                        errors.append(
                            "delivery blocked: waveform bug_consistency.verdict must be "
                            f"'consistent', got {verdict!r}"
                        )
                    elif result.get("deliver") is not True and verdict != "consistent":
                        warnings.append(
                            f"waveform consistency verdict is {verdict!r}; manual review "
                            "required before delivery"
                        )

                full_entries = payload.get("full_waveforms")
                if not isinstance(full_entries, list) or not full_entries:
                    errors.append(f"{json_rel}:full_waveforms must be a non-empty list")
                else:
                    for index, entry in enumerate(full_entries):
                        check_wave_entry(
                            entry,
                            f"{json_rel}:full_waveforms[{index}]",
                            FULL_WAVE_PREFIX,
                            True,
                            require_exists=full_dir.is_dir() or not is_deliver,
                        )
                window_entries = payload.get("window_waveforms")
                if not isinstance(window_entries, list) or not window_entries:
                    errors.append(f"{json_rel}:window_waveforms must be a non-empty list")
                else:
                    for index, entry in enumerate(window_entries):
                        check_wave_entry(
                            entry,
                            f"{json_rel}:window_waveforms[{index}]",
                            WINDOW_WAVE_PREFIX,
                            False,
                        )
                if report_path.is_file():
                    report_text = report_path.read_text(errors="replace")
                    for token in ("wavekit", "一致性", "run/wave_full", "run/wave/"):
                        if token not in report_text:
                            errors.append(f"{report_rel} must mention {token!r}")

    if policy_active:
        readme_path = root / "README.md"
        if readme_path.is_file():
            readme_text = readme_path.read_text(errors="replace")
            for required_ref in ("run/wave/", "report/wave_analysis_report.md"):
                if required_ref not in readme_text:
                    errors.append(
                        f"README.md must reference {required_ref} for waveform delivery"
                    )

    readme = root / "README.md"
    if readme.is_file():
        text = readme.read_text(errors="replace")
        if "SHA256SUMS" not in text:
            warnings.append("README.md does not mention SHA256SUMS")
        if "run_report" not in text and "报告" not in text:
            warnings.append("README.md does not reference the run report")
    return dedupe(errors), dedupe(warnings)


def validate_core_files(root: Path) -> list[str]:
    return [
        f"missing required file: {relative}"
        for relative in CORE_REQUIRED
        if not (root / relative).is_file()
    ]


def validate_program_artifacts(root: Path) -> list[str]:
    """Hard gate for delivered packages: every program has a same-stem four-piece set."""
    errors: list[str] = []
    programs_payload = load_json(root / "case" / "programs" / "programs.json")
    result = load_json(root / "run" / "result.json")
    if not isinstance(programs_payload, dict):
        return ["case/programs/programs.json is missing or invalid JSON"]
    if not isinstance(result, dict):
        return ["run/result.json is missing or invalid JSON"]
    if result.get("deliver") is not True:
        return errors
    programs = programs_payload.get("programs")
    if not isinstance(programs, list) or not programs:
        return ["case/programs/programs.json:programs must be a non-empty list"]

    four_piece = (
        ("binary", "bin", ".bin", "binary_sha256"),
        ("elf", "elf", ".elf", "elf_sha256"),
        ("disasm", "disasm", ".disasm", "disasm_sha256"),
        ("assembly", "src", ".s", "assembly_sha256"),
    )
    referenced: set[str] = set()
    by_name: dict[str, dict[str, Any]] = {}
    for index, entry in enumerate(programs):
        label = f"programs[{index}]"
        if not isinstance(entry, dict):
            errors.append(f"{label} is not an object")
            continue
        name = str(entry.get("name") or "")
        if name:
            by_name[name] = entry
        stems: dict[str, str] = {}
        for field, subdir, suffix, hash_key in four_piece:
            value = entry.get(field)
            if not isinstance(value, str) or not value.strip():
                errors.append(f"{label}.{field} is required for delivered packages")
                continue
            relative, inside = package_relative(value, root)
            if not inside or relative is None:
                errors.append(
                    f"{label}.{field} must be a package-relative path: {value}"
                )
                continue
            path = (root / relative).resolve()
            expected_dir = (root / "case" / "programs" / subdir).resolve()
            if path.parent != expected_dir:
                errors.append(
                    f"{label}.{field} must be directly under "
                    f"case/programs/{subdir}: {relative}"
                )
            if not path.is_file():
                errors.append(f"{label}.{field} file is missing: {relative}")
                continue
            referenced.add(path.as_posix())
            filename = path.name
            if not filename.endswith(suffix):
                errors.append(
                    f"{label}.{field} must end with {suffix}: {filename}"
                )
            else:
                stems[field] = filename[: -len(suffix)]
            expected_hash = entry.get(hash_key)
            if not expected_hash:
                errors.append(f"{label} missing required {hash_key}")
            elif sha256_file(path) != str(expected_hash).lower():
                errors.append(f"{label}.{hash_key} does not match {relative}")
        if len(stems) == len(four_piece) and len(set(stems.values())) != 1:
            errors.append(f"{label} four-piece filename stems differ: {stems}")

    for subdir in ("bin", "elf", "disasm"):
        directory = root / "case" / "programs" / subdir
        if not directory.is_dir():
            continue
        for path in sorted(directory.iterdir()):
            if path.is_file() and path.resolve().as_posix() not in referenced:
                errors.append(
                    f"retained {subdir} file not listed in programs.json: {path.name}"
                )

    result_programs = result.get("programs")
    if not isinstance(result_programs, list):
        errors.append("run/result.json:programs must be a list")
    else:
        mirrored_by_name = {
            str(item.get("name")): item
            for item in result_programs
            if isinstance(item, dict) and item.get("name")
        }
        if set(mirrored_by_name) != set(by_name):
            errors.append(
                "run/result.json programs differ from case/programs/programs.json"
            )
        else:
            for name, entry in by_name.items():
                mirrored = mirrored_by_name[name]
                for field in (
                    "binary",
                    "elf",
                    "disasm",
                    "assembly",
                    "binary_sha256",
                    "elf_sha256",
                    "disasm_sha256",
                    "assembly_sha256",
                ):
                    if entry.get(field) != mirrored.get(field):
                        errors.append(
                            f"run/result.json program {name!r} {field} differs "
                            "from case/programs/programs.json"
                        )
    return dedupe(errors)


def validate_metadata_files(root: Path) -> list[str]:
    return [
        f"missing required metadata file: {relative}"
        for relative in METADATA_REQUIRED
        if not (root / relative).is_file()
    ]


def build_package(root: Path) -> tuple[list[str], list[str]]:
    errors = validate_core_files(root)
    if errors:
        return errors, []
    issue = load_json(root / "case" / "issue.json", {})
    programs = load_json(root / "case" / "programs" / "programs.json", {})
    result = load_json(root / "run" / "result.json", {})
    version = load_json(root / "run" / "version.json", {})
    if not isinstance(issue, dict):
        errors.append("case/issue.json is not a JSON object")
        issue = {}
    if not isinstance(programs, dict):
        errors.append("case/programs/programs.json is not a JSON object")
        programs = {}
    if not isinstance(result, dict):
        errors.append("run/result.json is not a JSON object")
        result = {}
    if not isinstance(version, dict):
        errors.append("run/version.json is not a JSON object")
        version = {}

    errors.extend(validate_program_artifacts(root))

    versions = build_versions_payload(root, issue, result, version)
    write_json(root / "environment" / "versions.json", versions)

    dependencies = build_dependencies_payload(root, versions, result, version, programs)
    write_json(root / "environment" / "dependencies.json", dependencies)

    portability = build_portability_payload(
        root, issue, result, version, programs, dependencies
    )
    write_json(root / "validation" / "portability.json", portability)

    reproduce_path = root / "validation" / "reproduce.json"
    if not reproduce_path.is_file():
        write_json(reproduce_path, reproduce_stub(versions.get("issue_id")))

    manifest = build_manifest_payload(root, issue, result, version, programs)
    write_json(root / "manifest.json", manifest)
    sums_entries = build_sha256sums(root)

    manifest_sha = sha256_file(root / "manifest.json")
    sums_sha = sha256_file(root / "SHA256SUMS")
    integrity_errors = []
    if len(manifest.get("files", [])) == 0:
        integrity_errors.append("manifest.json has no files")
    integrity = {
        "schema_version": SCHEMA_VERSION,
        "issue_id": versions.get("issue_id"),
        "checked_at": now_iso(),
        "status": "pass" if not integrity_errors else "fail",
        "manifest": {
            "path": "manifest.json",
            "sha256": manifest_sha,
            "file_count": len(manifest.get("files", [])),
        },
        "sha256sums": {
            "path": "SHA256SUMS",
            "sha256": sums_sha,
            "entry_count": len(sums_entries),
        },
        "checked_files": len(sums_entries),
        "errors": integrity_errors,
        "warnings": [],
    }
    write_json(root / "validation" / "integrity.json", integrity)

    # Verify the freshly written package without rewriting anything.
    check_errors, check_warnings = check_package(root)
    errors.extend(check_errors)
    warnings = check_warnings
    return dedupe(errors), dedupe(warnings)


def check_package(root: Path) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    errors.extend(validate_core_files(root))
    errors.extend(validate_metadata_files(root))
    if errors:
        return dedupe(errors), dedupe(warnings)

    errors.extend(validate_program_artifacts(root))

    for relative, path in iter_files(root):
        if relative.endswith(".json"):
            try:
                json.loads(path.read_text())
            except (OSError, json.JSONDecodeError) as error:
                errors.append(f"invalid JSON {relative}: {error}")

    summary, manifest_errors, manifest_warnings = verify_manifest_and_sums(root)
    errors.extend(manifest_errors)
    warnings.extend(manifest_warnings)

    integrity = load_json(root / "validation" / "integrity.json")
    if not isinstance(integrity, dict):
        errors.append("validation/integrity.json is invalid JSON")
    else:
        if integrity.get("status") != "pass":
            errors.append(f"validation/integrity.json status is {integrity.get('status')!r}")
        manifest_sha = sha256_file(root / "manifest.json")
        sums_sha = sha256_file(root / "SHA256SUMS")
        manifest_meta = integrity.get("manifest") or {}
        sums_meta = integrity.get("sha256sums") or {}
        if manifest_meta.get("sha256") != manifest_sha:
            errors.append("validation/integrity.json manifest sha256 is stale")
        if sums_meta.get("sha256") != sums_sha:
            errors.append("validation/integrity.json SHA256SUMS sha256 is stale")
        if manifest_meta.get("file_count") != summary.get("manifest_file_count"):
            errors.append("validation/integrity.json manifest file count is stale")
        if sums_meta.get("entry_count") != summary.get("sha256sums_entry_count"):
            errors.append("validation/integrity.json SHA256SUMS entry count is stale")

    portability = load_json(root / "validation" / "portability.json")
    if not isinstance(portability, dict):
        errors.append("validation/portability.json is invalid JSON")
    else:
        for field in ("schema_version", "status", "self_contained", "emulator_in_package"):
            if field not in portability:
                errors.append(f"validation/portability.json missing {field}")
        if portability.get("status") == "fail":
            for message in portability.get("errors", []):
                errors.append(f"portability: {message}")
        elif portability.get("status") == "warn":
            for message in portability.get("warnings", []):
                warnings.append(f"portability: {message}")

    reproduce = load_json(root / "validation" / "reproduce.json")
    if not isinstance(reproduce, dict):
        errors.append("validation/reproduce.json is invalid JSON")
    else:
        for field in ("schema_version", "issue_id", "status", "environment", "checked_at", "commands", "observed", "comparison", "notes"):
            if field not in reproduce:
                errors.append(f"validation/reproduce.json missing {field}")
        if reproduce.get("status") == "not_run":
            warnings.append("validation/reproduce.json status is not_run (independent rerun not yet performed)")
        elif reproduce.get("status") not in {"pass", "fail", "blocked"}:
            errors.append(f"validation/reproduce.json invalid status: {reproduce.get('status')!r}")

    versions = load_json(root / "environment" / "versions.json")
    if not isinstance(versions, dict):
        errors.append("environment/versions.json is invalid JSON")
    else:
        for field in ("schema_version", "issue_id", "recorded_run", "current_host"):
            if field not in versions:
                errors.append(f"environment/versions.json missing {field}")

    dependencies = load_json(root / "environment" / "dependencies.json")
    if not isinstance(dependencies, dict):
        errors.append("environment/dependencies.json is invalid JSON")
    else:
        for field in ("schema_version", "issue_id", "binaries", "shared_libraries"):
            if field not in dependencies:
                errors.append(f"environment/dependencies.json missing {field}")

    optional_errors, optional_warnings = validate_optional_analyses(root)
    errors.extend(optional_errors)
    warnings.extend(optional_warnings)

    readme_path = root / "README.md"
    if readme_path.is_file():
        readme_text = readme_path.read_text(errors="replace")
        first_line = next(
            (line.strip() for line in readme_text.splitlines() if line.strip()), ""
        )
        issue_id = detect_issue_id(root, load_json(root / "case" / "issue.json", {}))
        if issue_id is not None and not first_line.startswith(f"# #{issue_id} "):
            errors.append(
                f"README.md first line should start with '# #{issue_id} '"
            )
        required_sections = (
            ("## 结论", "## Conclusion", "## Summary"),
            ("## 目录结构", "## Directory layout", "## Package layout", "## Layout"),
            ("## 快速校验", "## Integrity", "## Verification"),
            ("## 快速复跑", "## Quick start", "## Reproduce", "## Reproduction"),
            ("## 证据与判定", "## Evidence", "## Evidence and verdict"),
            ("## RISC-V 规范分析", "## RISC-V specification"),
            ("## 波形分析", "## Waveform"),
            ("## 已知限制与未验证项", "## Known limitations", "## Limitations"),
            ("## 文件来源", "## Provenance", "## File provenance"),
        )
        for alternatives in required_sections:
            if not any(heading in readme_text for heading in alternatives):
                errors.append(
                    f"README.md missing required section: {alternatives[0]}"
                )

    return dedupe(errors), dedupe(warnings)


def print_result(root: Path, errors: list[str], warnings: list[str], strict: bool, mode: str) -> int:
    print(f"package: {root}")
    print(f"mode: {mode}")
    print(f"errors: {len(errors)}")
    for message in errors:
        print(f"  ERROR: {message}")
    print(f"warnings: {len(warnings)}")
    for message in warnings:
        print(f"  WARN: {message}")
    if errors or (strict and warnings):
        print("result: FAIL")
        return 1
    print("result: PASS")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("issue_dir", type=Path, help="workplace/issue-N or deliver/issue-N")
    parser.add_argument("--check", action="store_true", help="Verify without writing files")
    parser.add_argument("--strict", action="store_true", help="Treat warnings as failures")
    args = parser.parse_args()

    root = args.issue_dir.resolve()
    if not root.is_dir():
        print(f"issue directory not found: {root}", file=sys.stderr)
        return 2

    if args.check:
        errors, warnings = check_package(root)
        return print_result(root, errors, warnings, args.strict, "check")

    errors, warnings = build_package(root)
    return print_result(root, errors, warnings, args.strict, "build")


if __name__ == "__main__":
    raise SystemExit(main())
