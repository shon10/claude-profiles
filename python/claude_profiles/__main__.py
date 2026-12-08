"""``claude-profiles`` command: runs the bundled script with your arguments."""

import os
import sys

from . import ClaudeProfilesError, script_path


def main() -> None:
    try:
        script = script_path()
    except ClaudeProfilesError as e:
        sys.exit(f"claude-profiles: {e}")
    os.execv("/bin/bash", ["/bin/bash", script, *sys.argv[1:]])


if __name__ == "__main__":
    main()
