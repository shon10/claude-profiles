"""Run more than one Claude desktop account side by side on macOS.

A thin Python wrapper around the ``claude-profiles`` command-line tool, which
ships inside this package. Every function runs the tool with ``--json`` and
returns plain dataclasses, so Python and the CLI always behave the same.

    import claude_profiles as cp

    cp.create("Work", theme="light")
    result = cp.login("Work", quit_others=True)
    for p in cp.list_profiles():
        print(p.name, p.account, p.open)

Unofficial community project. Not made, endorsed or supported by Anthropic.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import threading
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Dict, List, Optional, Sequence, Tuple

__version__ = "0.1.1"

__all__ = [
    "Check",
    "ClaudeProfilesError",
    "DoctorReport",
    "LoginResult",
    "Profile",
    "RemoveResult",
    "create",
    "doctor",
    "get_profile",
    "list_profiles",
    "login",
    "open_profile",
    "remove",
    "script_path",
    "set_theme",
    "shared_accounts",
    "version",
]

THEMES = ("light", "dark", "system")


class ClaudeProfilesError(RuntimeError):
    """The claude-profiles tool reported an error.

    ``exit_code`` is 1 for errors and 2 for bad arguments; ``stderr`` holds the
    tool's full message output.
    """

    def __init__(self, message: str, exit_code: int, stderr: str = "") -> None:
        super().__init__(message)
        self.exit_code = exit_code
        self.stderr = stderr


@dataclass(frozen=True)
class Profile:
    """One Claude profile. ``default`` is the normal Claude app."""

    name: str
    open: bool
    pid: Optional[int]
    account: Optional[str]
    """Claude's internal account ID, or None if never signed in."""
    theme: str
    app: str
    data_dir: str

    @classmethod
    def _from_json(cls, d: Dict[str, Any]) -> "Profile":
        return cls(
            name=d["name"],
            open=d["open"],
            pid=d["pid"],
            account=d["account"],
            theme=d["theme"],
            app=d["app"],
            data_dir=d["dataDir"],
        )


@dataclass(frozen=True)
class Check:
    """One doctor check. ``details`` holds extra fields such as ``paths``."""

    id: str
    ok: bool
    fixed: bool
    message: str
    details: Dict[str, Any] = field(default_factory=dict)


@dataclass(frozen=True)
class DoctorReport:
    ok: bool
    problems: int
    checks: List[Check]

    def failed(self) -> List[Check]:
        return [c for c in self.checks if not c.ok and not c.fixed]


@dataclass(frozen=True)
class LoginResult:
    profile: str
    signed_in: bool
    account: Optional[str]
    previous_account: Optional[str]
    shared_with: List[str]
    """Other profiles signed in to the same account (usually a mistake)."""
    reopened: List[str]


@dataclass(frozen=True)
class RemoveResult:
    removed: str
    app: str
    data_dir: str
    data_removed: bool


def script_path() -> str:
    """Path of the bundled ``claude-profiles`` script.

    Set ``CLAUDE_PROFILES_BIN`` to use another copy (for example a fork).
    """
    override = os.environ.get("CLAUDE_PROFILES_BIN")
    if override:
        return override
    here = Path(__file__).resolve().parent
    for candidate in (here / "_bin" / "claude-profiles", here.parents[1] / "bin" / "claude-profiles"):
        if candidate.is_file():
            return str(candidate)
    raise ClaudeProfilesError("claude-profiles script not found; reinstall the package", 1)


def _run(args: Sequence[str], *, yes: bool = False, ok_codes: Tuple[int, ...] = (0,),
         echo: bool = False, timeout: Optional[float] = None) -> Dict[str, Any]:
    if sys.platform != "darwin" and not os.environ.get("CLAUDE_PROFILES_BIN"):
        raise ClaudeProfilesError("claude-profiles only works on macOS", 1)
    cmd = ["/bin/bash", script_path(), "--json"] + (["--yes"] if yes else []) + list(args)
    err_lines: List[str] = []
    out_parts: List[str] = []
    with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          stdin=subprocess.DEVNULL, text=True) as proc:
        assert proc.stderr is not None and proc.stdout is not None
        stdout = proc.stdout
        reader = threading.Thread(target=lambda: out_parts.append(stdout.read()), daemon=True)
        reader.start()
        try:
            # Messages for people arrive on stderr; pass them on live when asked.
            for line in proc.stderr:
                err_lines.append(line)
                if echo:
                    sys.stderr.write(line)
                    sys.stderr.flush()
            code = proc.wait(timeout=timeout)
            reader.join()
        except BaseException:
            proc.kill()
            raise
    out = "".join(out_parts)
    stderr = "".join(err_lines)
    if code not in ok_codes:
        msgs = [l[len("claude-profiles: "):] for l in err_lines if l.startswith("claude-profiles: ")]
        raise ClaudeProfilesError((msgs[-1] if msgs else stderr.strip() or f"exit code {code}").strip(), code, stderr)
    try:
        return json.loads(out) if out.strip() else {}
    except json.JSONDecodeError as e:
        raise ClaudeProfilesError(f"unexpected output from claude-profiles: {out[:200]!r}", code, stderr) from e


def version() -> str:
    """Version of the claude-profiles script being used."""
    return _run(["--version"])["version"]


def list_profiles() -> List[Profile]:
    """All profiles, ``default`` first."""
    return [Profile._from_json(p) for p in _run(["list"])["profiles"]]


def shared_accounts() -> List[Tuple[str, str]]:
    """Pairs of profiles signed in to the same account."""
    return [(a, b) for a, b in _run(["list"])["sharedAccounts"]]


def get_profile(name: str) -> Optional[Profile]:
    """The profile called ``name`` (case-insensitive), or None."""
    for p in list_profiles():
        if p.name.lower() == name.lower():
            return p
    return None


def create(name: str, *, theme: Optional[str] = None, force: bool = False) -> Profile:
    """Create a profile: an app called "Claude <name>" with its own login.

    ``force=True`` rebuilds an existing launcher (the login is kept) or replaces
    another app of that name, moving it to the Bin.
    """
    args = ["create", name]
    if theme is not None:
        args += ["--theme", theme]
    if force:
        args.append("--force")
    return Profile._from_json(_run(args)["profile"])


def set_theme(name: str, theme: str) -> Profile:
    """Give a closed profile its own theme: ``light``, ``dark`` or ``system``."""
    return Profile._from_json(_run(["theme", name, theme])["profile"])


def open_profile(name: str) -> None:
    """Open a profile's Claude window."""
    _run(["open", name])


def login(name: str, *, quit_others: bool = False, timeout: int = 600, echo: bool = True) -> LoginResult:
    """Open a profile and wait for it to be signed in to an account.

    Other Claude windows must be closed first, or the sign-in can land in them.
    ``quit_others=True`` quits them and reopens them afterwards. Instructions for
    the person signing in are printed to stderr unless ``echo=False``.
    """
    args = ["login", name, "--timeout", str(int(timeout))]
    if quit_others:
        args.append("--quit-others")
    d = _run(args, yes=quit_others, echo=echo)
    return LoginResult(
        profile=d["profile"],
        signed_in=d["signedIn"],
        account=d["account"],
        previous_account=d["previousAccount"],
        shared_with=list(d["sharedWith"]),
        reopened=list(d["reopened"]),
    )


def remove(name: str, *, data: bool = False) -> RemoveResult:
    """Move a profile's app to the Bin; with ``data=True`` its login and settings too."""
    args = ["remove", name] + (["--data"] if data else [])
    d = _run(args, yes=data)
    return RemoveResult(removed=d["removed"], app=d["app"], data_dir=d["dataDir"], data_removed=d["dataRemoved"])


def doctor(*, fix: bool = False) -> DoctorReport:
    """Check for setups that send sign-ins to the wrong app; ``fix=True`` repairs them."""
    d = _run(["doctor"] + (["--fix"] if fix else []), yes=fix, ok_codes=(0, 3))
    checks = []
    for c in d["checks"]:
        extra = {k: v for k, v in c.items() if k not in ("id", "ok", "fixed", "message")}
        checks.append(Check(id=c["id"], ok=c["ok"], fixed=c["fixed"], message=c["message"], details=extra))
    return DoctorReport(ok=d["ok"], problems=d["problems"], checks=checks)
