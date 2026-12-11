#!/usr/bin/env python3
"""Report build errors in one Actions annotation, without uploading log files."""

from pathlib import Path
import sys


def failure_message(text: str) -> str:
    lines = text.splitlines()
    # Parallel Gradle task output can follow compiler failures. Prefer actual compiler diagnostics
    # instead of tailing a mixture of errors and hundreds of successful task names.
    compiler = [line for line in lines if line.startswith("e: ")]
    if compiler:
        return "\n".join(compiler[:60])
    for index, line in enumerate(lines):
        if line.startswith("FAILURE:") or "What went wrong" in line:
            return "\n".join(lines[index : index + 60])
    return "\n".join(lines[-60:]) or "Gradle failed without diagnostic output."


def annotation(message: str) -> str:
    # Escape command data, not the log file itself. One multi-line annotation avoids GitHub's
    # per-step annotation limit hiding the meaningful messages behind task-status annotations.
    escaped = message[:50000].replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    return f"::error title=assembleFossRelease failed::{escaped}"


if __name__ == "__main__":
    message = failure_message(Path(sys.argv[1]).read_text(errors="replace"))
    # GitHub also truncates individual annotation messages. Split below that limit, while staying
    # below the per-step error-annotation count limit (the process-exit annotation uses one slot).
    remaining = message
    for _ in range(8):
        if not remaining:
            break
        chunk, remaining = remaining[:3000], remaining[3000:]
        print(annotation(chunk))
