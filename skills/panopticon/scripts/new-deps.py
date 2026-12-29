#!/usr/bin/env python3
"""Flag dependencies added in manifests compared with a base commit.

Usage: new-deps.py --base REF [--head REF] [--approved]
                   [--path DIR]... [--exclude GLOB]...

Offline, stdlib-only check intended for pull request CI. Compares declared
dependencies in package.json, pyproject.toml, and requirements*.txt files
between the merge-base of --base and --head (or the working tree when --head
is omitted). A dependency is its name plus where it comes from, so pointing a
known name at an alias, URL, git repository or other index counts as new, and
so does a new package index. A version bump does not.

Exit codes:
  0  No new dependencies, or --approved was set after listing them
  1  One or more new dependencies found and not approved
  2  Error (missing ref / shallow clone, zero manifests, or unreadable/malformed manifest)
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import os
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath
from typing import Any

SKIP_DIRS = frozenset(
    {"node_modules", ".venv", "venv", ".git", "dist", "build", "__pycache__"}
)
JS_SECTIONS = (
    "dependencies",
    "optionalDependencies",
    "peerDependencies",
    "devDependencies",
)
PEP508_RE = re.compile(
    r"^([A-Za-z0-9](?:[A-Za-z0-9._-]*[A-Za-z0-9])?)(?=$|[\s\[<>=!~;@])"
)
INLINE_OPT_RE = re.compile(
    r"\s+--(?:hash|global-option|install-option|config-settings)(?:=|\s+)\S+"
)
COMMENT_RE = re.compile(r"(?:^|\s+)#.*$")
EDITABLE_RE = re.compile(r"^(?:-e|--editable)(?:=|\s+)(.+)$")
INDEX_OPT_RE = re.compile(
    r"(?:^|\s)(--index-url|--pypi-url|--extra-index-url|--find-links|-i|-f)"
    r"(?:\s*=\s*|\s+|(?<=-[if]))(\S+)"
)
INDEX_OPT_NAMES = {
    "-i": "--index-url",
    "--pypi-url": "--index-url",
    "-f": "--find-links",
}
INCLUDE_OPT_RE = re.compile(
    r"(?:^|\s)(--requirement|--constraint|-r|-c)(?:\s*=\s*|\s+|(?<=-[rc]))(\S+)"
)
INCLUDE_OPT_NAMES = {"-r": "--requirement", "-c": "--constraint"}
PEP508_URL_RE = re.compile(r"^(?:\[[^\]]*\])?\s*@\s*([^\s;]+)")
USERINFO_RE = re.compile(r"(?<=://)[^/\s@]+@")
LOCAL_PATH_PREFIXES = ("./", "../", "/")
# Keys of a uv or Poetry table that say where a package comes from, not its version.
SOURCE_KEYS = ("git", "url", "path", "file", "index", "source", "subdirectory")

DepKey = tuple[str, str]  # (normalized_name, source); source is "" for the registry
DepEntry = tuple[str, str, str]  # (section, display_name, spec)


class CheckError(Exception):
    """Fatal check error that must exit 2 even when --approved is set."""


def fail(message: str) -> None:
    print(f"ERROR: {message}", file=sys.stderr)
    sys.exit(2)


def run_git(*args: str, text: bool = False) -> subprocess.CompletedProcess[Any]:
    return subprocess.run(
        ["git", "-c", "core.quotePath=false", *args],
        capture_output=True,
        text=text,
        check=False,
    )


def enter_repo_root(paths: list[str] | None) -> list[str]:
    """Move to the repo root and return --path values relative to it.

    git ls-tree and ls-files print paths relative to the current folder, but
    git show and git diff use the root: from a subfolder they would not match.
    """
    proc = run_git("rev-parse", "--show-toplevel")
    if proc.returncode != 0:
        detail = proc.stderr.decode("utf-8", errors="replace").strip()
        raise CheckError(f"Not inside a git working tree ({detail})")
    # realpath on both sides: git prints the root with its symlinks resolved.
    root = os.path.realpath(os.fsdecode(proc.stdout).rstrip("\n"))
    absolute = [os.path.realpath(path) for path in paths or [root]]
    os.chdir(root)
    return [os.path.relpath(path, root) for path in absolute]


def resolve_merge_base(base: str, head: str | None) -> str:
    target = head if head is not None else "HEAD"
    proc = run_git("merge-base", base, target, text=True)
    if proc.returncode != 0:
        detail = proc.stderr.strip() or proc.stdout.strip() or "unknown error"
        raise CheckError(
            f"Could not compute merge-base of '{base}' and '{target}' ({detail}). "
            "In CI, ensure checkout uses fetch-depth: 0."
        )
    merge_base = proc.stdout.strip()
    if not merge_base:
        raise CheckError(
            f"Empty merge-base for '{base}' and '{target}'. "
            "In CI, ensure checkout uses fetch-depth: 0."
        )
    return merge_base


def is_manifest(path: str) -> bool:
    parts = PurePosixPath(path).parts
    if not parts:
        return False
    parents = parts[:-1]
    if any(part in SKIP_DIRS for part in parents):
        return False
    name = parts[-1]
    if name in {"package.json", "pyproject.toml", "requirements.txt"}:
        return True
    if name.startswith(("requirements-", "requirements_")) and name.endswith(".txt"):
        return True
    return "requirements" in parents and name.endswith(".txt")


def filter_manifests(paths: list[str], excludes: list[str]) -> set[str]:
    result: set[str] = set()
    for raw in paths:
        if not raw:
            continue
        if is_manifest(raw) and not any(
            fnmatch.fnmatch(raw, pattern) for pattern in excludes
        ):
            result.add(raw)
    return result


def list_tree_manifests(
    ref: str, search_paths: list[str], excludes: list[str]
) -> set[str]:
    proc = run_git("ls-tree", "-r", "-z", "--name-only", ref, "--", *search_paths)
    if proc.returncode != 0:
        detail = proc.stderr.decode("utf-8", errors="replace").strip()
        raise CheckError(f"git ls-tree failed for '{ref}': {detail}")
    entries = proc.stdout.decode("utf-8", errors="surrogateescape").split("\0")
    return filter_manifests(entries, excludes)


def list_worktree_manifests(search_paths: list[str], excludes: list[str]) -> set[str]:
    proc = run_git("ls-files", "-z", "-co", "--exclude-standard", "--", *search_paths)
    if proc.returncode != 0:
        detail = proc.stderr.decode("utf-8", errors="replace").strip()
        raise CheckError(f"git ls-files failed: {detail}")
    entries = proc.stdout.decode("utf-8", errors="surrogateescape").split("\0")
    existing = [p for p in entries if p and os.path.lexists(p)]
    return filter_manifests(existing, excludes)


def detect_renames(
    merge_base: str, head: str | None, search_paths: list[str]
) -> dict[str, str]:
    args = ["diff", "-M", "--diff-filter=R", "--name-status", "-z", merge_base]
    if head is not None:
        args.append(head)
    args.extend(["--", *search_paths])
    proc = run_git(*args)
    if proc.returncode != 0:
        detail = proc.stderr.decode("utf-8", errors="replace").strip()
        raise CheckError(f"git diff rename detection failed: {detail}")
    tokens = proc.stdout.decode("utf-8", errors="surrogateescape").split("\0")
    renames: dict[str, str] = {}
    i = 0
    while i < len(tokens):
        status = tokens[i]
        if not status:
            i += 1
            continue
        if status.startswith("R") and i + 2 < len(tokens):
            old_path, new_path = tokens[i + 1], tokens[i + 2]
            if old_path and new_path:
                renames[new_path] = old_path
            i += 3
        else:
            i += 1
    return renames


def read_ref_file(ref: str, path: str) -> str:
    proc = run_git("show", f"{ref}:{path}")
    if proc.returncode != 0:
        detail = proc.stderr.decode("utf-8", errors="replace").strip()
        raise CheckError(f"Could not read '{path}' at '{ref}': {detail}")
    try:
        return proc.stdout.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise CheckError(f"'{path}' at '{ref}' is not valid UTF-8: {exc}") from exc


def read_worktree_file(path: str) -> str:
    try:
        return Path(path).read_bytes().decode("utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        raise CheckError(f"Could not read '{path}' from working tree: {exc}") from exc


def normalize_py_name(name: str) -> str:
    return re.sub(r"[-_.]+", "-", name).lower()


def parse_pep508(requirement: str) -> tuple[str, str, str]:
    """Return (normalized_key, display_name, spec) for a PEP 508 requirement or URL."""
    stripped = requirement.strip()
    match = PEP508_RE.match(stripped)
    if match:
        name = match.group(1)
        spec = stripped[match.end() :].strip()
        return normalize_py_name(name), name, spec
    return stripped, stripped, ""


def _add_index_tables(deps: dict[DepKey, DepEntry], section: str, tables: Any) -> None:
    for table in tables if isinstance(tables, list) else []:
        if isinstance(table, dict):
            _add_index(deps, section, table.get("url"))


def _add_include(
    deps: dict[DepKey, DepEntry],
    path: str,
    option: str,
    target: str,
    scanned: set[str],
) -> None:
    """Record a -r or -c target, unless this run reads that file anyway."""
    if "://" not in target:
        target = os.path.normpath(os.path.join(os.path.dirname(path), target))
        if target in scanned:
            return
    _add_dep(deps, f"include {option}", option, "(included file)", target, target)


def _js_source(spec: str) -> str:
    """Return where a package.json spec installs from, or "" for the registry."""
    if spec.startswith(("npm:", "jsr:")):
        at = spec.rfind("@")
        return spec[:at] if at > spec.index(":") + 1 else spec
    if spec.startswith("catalog:") or not (":" in spec or "/" in spec):
        return ""
    return spec.partition("#")[0]


def _pep508_source(spec: str) -> str:
    """Return the URL of a `name @ URL` requirement without its git ref, or ""."""
    match = PEP508_URL_RE.match(spec)
    if not match:
        return ""
    url = match.group(1).partition("#")[0]
    if url.startswith("git+"):
        # An @ before the path is the user name, not a ref.
        scheme, sep, rest = url.partition("://")
        host, slash, path = rest.partition("/")
        return scheme + sep + host + slash + path.partition("@")[0]
    return url


def _table_source(value: Any) -> str:
    """Return the source keys of a uv or Poetry table (or list of them), or ""."""
    found = []
    for item in value if isinstance(value, list) else [value]:
        if isinstance(item, dict):
            source = {key: item[key] for key in SOURCE_KEYS if key in item}
            if source:
                found.append(json.dumps(source, sort_keys=True))
    return " ".join(sorted(found))


def _add_dep(
    deps: dict[DepKey, DepEntry],
    key: str,
    section: str,
    name: str,
    spec: str,
    source: str = "",
) -> None:
    deps.setdefault((key, USERINFO_RE.sub("", source)), (section, name, spec))


def _add_index(deps: dict[DepKey, DepEntry], section: str, url: Any) -> None:
    if isinstance(url, str) and url:
        _add_dep(deps, f"index {section}", section, "(package index)", url, url)


def parse_package_json(path: str, content: str, label: str) -> dict[DepKey, DepEntry]:
    try:
        data = json.loads(content)
    except json.JSONDecodeError as exc:
        raise CheckError(f"Malformed JSON in '{path}' ({label}): {exc}") from exc
    if not isinstance(data, dict):
        raise CheckError(
            f"Expected JSON object in '{path}' ({label}), got {type(data).__name__}"
        )
    deps: dict[DepKey, DepEntry] = {}
    for section in JS_SECTIONS:
        if section not in data:
            continue
        entries = data[section]
        if not isinstance(entries, dict):
            raise CheckError(
                f"Expected object for '{section}' in '{path}' ({label}), "
                f"got {type(entries).__name__}"
            )
        for name, spec in entries.items():
            if isinstance(spec, str) and spec.startswith("workspace:"):
                continue
            _add_dep(
                deps, name, section, name, str(spec), _js_source(str(spec).strip())
            )
    return deps


def _collect_uv_workspace_members(data: dict[str, Any]) -> set[str]:
    members: set[str] = set()
    tool = data.get("tool")
    if not isinstance(tool, dict):
        return members
    uv = tool.get("uv")
    if not isinstance(uv, dict):
        return members
    sources = uv.get("sources")
    if not isinstance(sources, dict):
        return members
    for raw_name, value in sources.items():
        if (isinstance(value, dict) and value.get("workspace") is True) or (
            isinstance(value, list)
            and len(value) > 0
            and all(
                isinstance(item, dict) and item.get("workspace") is True
                for item in value
            )
        ):
            members.add(normalize_py_name(str(raw_name)))
    return members


def _collect_uv_sources(data: dict[str, Any]) -> dict[str, str]:
    """Return {normalized_name: source} for [tool.uv.sources]."""
    tool = data.get("tool")
    uv = tool.get("uv") if isinstance(tool, dict) else None
    sources = uv.get("sources") if isinstance(uv, dict) else None
    if not isinstance(sources, dict):
        return {}
    return {normalize_py_name(name): _table_source(v) for name, v in sources.items()}


def _format_poetry_spec(spec: Any) -> str:
    if isinstance(spec, str):
        return spec
    if isinstance(spec, dict):
        version = spec.get("version")
        if len(spec) == 1 and isinstance(version, str):
            return version
        return json.dumps(spec, sort_keys=True)
    return str(spec)


def _extract_pep508_list(
    deps: dict[DepKey, DepEntry],
    items: Any,
    section: str,
    workspace_members: set[str],
    uv_sources: dict[str, str],
    skip_non_str: bool = False,
) -> None:
    if not isinstance(items, list):
        return
    for item in items:
        if not isinstance(item, str):
            if skip_non_str:
                continue
            raise CheckError(
                f"Expected string entry in '{section}', got {type(item).__name__}"
            )
        if not item.strip():
            continue
        key, name, spec = parse_pep508(item)
        if key in workspace_members:
            continue
        uv_source = uv_sources.get(key, "")
        source = " ".join(filter(None, (_pep508_source(spec), uv_source)))
        shown = f"{spec} {uv_source}".strip()
        _add_dep(deps, key, section, name, shown, source)


def _extract_poetry_dict(
    deps: dict[DepKey, DepEntry],
    mapping: Any,
    section: str,
    workspace_members: set[str],
) -> None:
    if not isinstance(mapping, dict):
        return
    for raw_name, raw_spec in mapping.items():
        key = normalize_py_name(str(raw_name))
        if key == "python" or key in workspace_members:
            continue
        _add_dep(
            deps,
            key,
            section,
            raw_name,
            _format_poetry_spec(raw_spec),
            _table_source(raw_spec),
        )


def parse_pyproject_toml(path: str, content: str, label: str) -> dict[DepKey, DepEntry]:
    try:
        import tomllib
    except ImportError as exc:
        raise CheckError(
            "Python 3.11+ (tomllib) is required to parse pyproject.toml"
        ) from exc

    try:
        data = tomllib.loads(content)
    except tomllib.TOMLDecodeError as exc:
        raise CheckError(f"Malformed TOML in '{path}' ({label}): {exc}") from exc

    workspace_members = _collect_uv_workspace_members(data)
    uv_sources = _collect_uv_sources(data)
    deps: dict[DepKey, DepEntry] = {}

    project = data.get("project")
    if isinstance(project, dict):
        _extract_pep508_list(
            deps,
            project.get("dependencies"),
            "project.dependencies",
            workspace_members,
            uv_sources,
        )
        optional = project.get("optional-dependencies")
        if isinstance(optional, dict):
            for group, items in optional.items():
                _extract_pep508_list(
                    deps,
                    items,
                    f"project.optional-dependencies.{group}",
                    workspace_members,
                    uv_sources,
                )

    dep_groups = data.get("dependency-groups")
    if isinstance(dep_groups, dict):
        for group, items in dep_groups.items():
            _extract_pep508_list(
                deps,
                items,
                f"dependency-groups.{group}",
                workspace_members,
                uv_sources,
                skip_non_str=True,
            )

    tool = data.get("tool")
    if isinstance(tool, dict):
        uv = tool.get("uv")
        if isinstance(uv, dict):
            _extract_pep508_list(
                deps,
                uv.get("dev-dependencies"),
                "tool.uv.dev-dependencies",
                workspace_members,
                uv_sources,
            )
            for prefix, table in (("tool.uv", uv), ("tool.uv.pip", uv.get("pip"))):
                if not isinstance(table, dict):
                    continue
                for option in ("index-url", "extra-index-url", "find-links"):
                    value = table.get(option)
                    for url in value if isinstance(value, list) else [value]:
                        _add_index(deps, f"{prefix}.{option}", url)
            _add_index_tables(deps, "tool.uv.index", uv.get("index"))

        poetry = tool.get("poetry")
        if isinstance(poetry, dict):
            _add_index_tables(deps, "tool.poetry.source", poetry.get("source"))
            _extract_poetry_dict(
                deps,
                poetry.get("dependencies"),
                "tool.poetry.dependencies",
                workspace_members,
            )
            _extract_poetry_dict(
                deps,
                poetry.get("dev-dependencies"),
                "tool.poetry.dev-dependencies",
                workspace_members,
            )
            groups = poetry.get("group")
            if isinstance(groups, dict):
                for group, group_cfg in groups.items():
                    if isinstance(group_cfg, dict):
                        _extract_poetry_dict(
                            deps,
                            group_cfg.get("dependencies"),
                            f"tool.poetry.group.{group}.dependencies",
                            workspace_members,
                        )

    build_system = data.get("build-system")
    if isinstance(build_system, dict):
        _extract_pep508_list(
            deps,
            build_system.get("requires"),
            "build-system.requires",
            workspace_members,
            uv_sources,
        )

    return deps


def _join_continuations(content: str) -> list[str]:
    joined: list[str] = []
    current = ""
    for raw_line in content.splitlines():
        if raw_line.endswith("\\"):
            current += raw_line[:-1]
        else:
            current += raw_line
            joined.append(current)
            current = ""
    if current:
        joined.append(current)
    return joined


def _is_local_path(value: str) -> bool:
    return value == "." or value.startswith(LOCAL_PATH_PREFIXES)


def parse_requirements_txt(
    path: str, content: str, scanned: set[str]
) -> dict[DepKey, DepEntry]:
    deps: dict[DepKey, DepEntry] = {}
    for raw_line in _join_continuations(content):
        line = COMMENT_RE.sub("", raw_line).strip()
        if not line:
            continue
        editable_match = EDITABLE_RE.match(line)
        if editable_match:
            target = editable_match.group(1).strip()
            target = INLINE_OPT_RE.sub("", target).strip()
            if not target or _is_local_path(target):
                continue
            line = target
        elif line.startswith("-"):
            for option, url in INDEX_OPT_RE.findall(line):
                _add_index(deps, INDEX_OPT_NAMES.get(option, option), url.strip("\"'"))
            for option, target in INCLUDE_OPT_RE.findall(line):
                option = INCLUDE_OPT_NAMES.get(option, option)
                _add_include(deps, path, option, target.strip("\"'"), scanned)
            continue
        else:
            line = INLINE_OPT_RE.sub("", line).strip()
            if not line or _is_local_path(line):
                continue
        key, name, spec = parse_pep508(line)
        _add_dep(deps, key, "requirements", name, spec, _pep508_source(spec))
    return deps


def parse_manifest(
    path: str, content: str, label: str, scanned: set[str]
) -> dict[DepKey, DepEntry]:
    name = PurePosixPath(path).name
    if name == "package.json":
        return parse_package_json(path, content, label)
    if name == "pyproject.toml":
        return parse_pyproject_toml(path, content, label)
    return parse_requirements_txt(path, content, scanned)


def _escape_cell(value: str) -> str:
    # An index or git URL may carry a token, and this table ends up in CI logs.
    value = USERINFO_RE.sub("***@", value)
    return value.replace("|", "\\|").replace("\n", " ")


def print_table(rows: list[tuple[str, str, str, str]]) -> None:
    print("| Manifest | Section | Package | Spec |")
    print("| --- | --- | --- | --- |")
    for manifest, section, package, spec in rows:
        print(
            f"| {_escape_cell(manifest)} | {_escape_cell(section)} "
            f"| {_escape_cell(package)} | {_escape_cell(spec)} |"
        )


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--base", required=True, help="Base git ref to compare against")
    parser.add_argument(
        "--head",
        default=None,
        help="Head git ref (defaults to working tree when omitted)",
    )
    parser.add_argument(
        "--approved",
        action="store_true",
        help="Exit 0 after listing new dependencies",
    )
    parser.add_argument(
        "--path",
        action="append",
        dest="paths",
        default=None,
        help="Limit manifest discovery to this path (repeatable)",
    )
    parser.add_argument(
        "--exclude",
        action="append",
        dest="excludes",
        default=[],
        help="Exclude manifests whose path from the repo root matches (repeatable)",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    try:
        search_paths = enter_repo_root(args.paths)
        merge_base = resolve_merge_base(args.base, args.head)
        base_manifests = list_tree_manifests(merge_base, search_paths, args.excludes)
        if args.head is not None:
            head_manifests = list_tree_manifests(args.head, search_paths, args.excludes)
        else:
            head_manifests = list_worktree_manifests(search_paths, args.excludes)

        checked = len(base_manifests | head_manifests)
        if checked == 0:
            raise CheckError("No manifests found to check.")

        renames = detect_renames(merge_base, args.head, search_paths)

        new_deps: list[tuple[str, str, str, str]] = []
        for path in sorted(head_manifests):
            old_path = renames.get(path, path)
            head_content = (
                read_ref_file(args.head, path)
                if args.head is not None
                else read_worktree_file(path)
            )
            head_deps = parse_manifest(path, head_content, "head", head_manifests)
            if old_path in base_manifests:
                base_content = read_ref_file(merge_base, old_path)
                base_deps = parse_manifest(
                    old_path, base_content, "base", base_manifests
                )
            else:
                base_deps = {}
            for key, (section, display_name, spec) in head_deps.items():
                if key not in base_deps:
                    new_deps.append((path, section, display_name, spec))
    except CheckError as exc:
        fail(str(exc))

    if not new_deps:
        print(f"OK: no new dependencies (checked {checked} manifest(s))")
        return 0

    print_table(new_deps)
    count = len(new_deps)
    if args.approved:
        print(
            f"APPROVED: {count} new dependency(ies) allowed "
            f"(checked {checked} manifest(s))"
        )
        return 0

    print(
        f"BLOCKED: {count} new dependency(ies) in diff "
        f"(checked {checked} manifest(s)). Review them and add the "
        "deps-approved label, or remove them."
    )
    return 1


if __name__ == "__main__":
    sys.exit(main())
