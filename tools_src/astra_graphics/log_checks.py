"""Classify diagnostics without mistaking known engine teardown for a bad frame."""

import re

TEARDOWN = re.compile(
    r"^ERROR: (?:[0-9]+ resources? still in use at exit \(run with --verbose for details\)\."
    r"|[0-9]+ RID allocations? of type '.+' were leaked at exit\."
    r"|Pages in use exist at exit in PagedAllocator: .+)$"
)


def split_engine_errors(text):
    """Only classify known shutdown diagnostics *after* the final memory probe."""
    rendering_errors, cleanup_errors = [], []
    finalized = False
    for line in text.splitlines():
        if line.startswith("QA_MEM "):
            finalized = True
        elif line.startswith("ERROR:") or "SCRIPT ERROR:" in line:
            if finalized and TEARDOWN.fullmatch(line):
                cleanup_errors.append(line)
            else:
                rendering_errors.append(line)
    return rendering_errors, cleanup_errors
