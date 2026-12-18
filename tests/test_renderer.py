#!/usr/bin/env python3
import os
import subprocess
import sys
import tempfile
from pathlib import Path


def run_renderer(binary: str, args: list[str], stdin_bytes: bytes | None = None):
    return subprocess.run(
        [binary, *args],
        input=stdin_bytes,
        capture_output=True,
        check=False,
    )


def test_gfm_features(binary: str) -> None:
    md = (
        "# Title\n"
        "##Permissive Heading\n\n"
        "Some **bold**, _italic_, ~~struck~~, and https://example.com.\n\n"
        "- [x] Done\n"
        "- [ ] Todo\n\n"
        "| A | B |\n"
        "|---|---|\n"
        "| 1 | 2 |\n\n"
        "```c\nint x = 1;\n```\n\n"
        "<details><summary>More</summary>Inline HTML</details>\n"
    )
    res = run_renderer(binary, ["-"], stdin_bytes=md.encode("utf-8"))
    assert res.returncode == 0, res.stderr.decode("utf-8", errors="replace")
    out = res.stdout.decode("utf-8")
    assert "<h1>Title</h1>" in out, out
    assert "<h2>Permissive Heading</h2>" in out, out
    assert "<strong>bold</strong>" in out, out
    assert "<em>italic</em>" in out, out
    assert "<del>struck</del>" in out, out
    assert '<a href="https://example.com">https://example.com</a>' in out, out
    assert 'type="checkbox"' in out and "checked" in out, out
    assert "<table>" in out and "<td>1</td>" in out, out
    assert '<code class="language-c">' in out, out
    assert "<details><summary>More</summary>Inline HTML</details>" in out, out
    assert res.stderr == b"", f"unexpected stderr: {res.stderr!r}"


def test_file_and_utf8_bom(binary: str) -> None:
    with tempfile.NamedTemporaryFile(suffix=".md", delete=False) as tmp:
        tmp.write(b"\xef\xbb\xbf# Caf\xc3\xa9\n")
        path = tmp.name
    try:
        res = run_renderer(binary, [path])
        assert res.returncode == 0, res.stderr
        out = res.stdout.decode("utf-8")
        assert out.strip() == "<h1>Café</h1>", repr(out)
        assert "\ufeff" not in out
    finally:
        os.unlink(path)


def test_empty_file_and_empty_stdin(binary: str) -> None:
    res_stdin = run_renderer(binary, [], stdin_bytes=b"")
    assert res_stdin.returncode == 0
    assert res_stdin.stdout == b""

    with tempfile.NamedTemporaryFile(suffix=".md", delete=False) as tmp:
        path = tmp.name
    try:
        res_file = run_renderer(binary, [path])
        assert res_file.returncode == 0
        assert res_file.stdout == b""
    finally:
        os.unlink(path)


def test_error_handling(binary: str) -> None:
    missing = run_renderer(binary, ["/nonexistent/path/to/file.md"])
    assert missing.returncode != 0
    assert b"cannot open" in missing.stderr

    bad_usage = run_renderer(binary, ["a.md", "b.md"])
    assert bad_usage.returncode == 2
    assert b"usage:" in bad_usage.stderr


def test_plugin_template_substituted(plugin_path: str) -> None:
    content = Path(plugin_path).read_text(encoding="utf-8")
    assert "@MD_RENDERER_BIN@" not in content
    assert "sushi-md-html" in content
    assert "plugin-api-1.js" in content
    assert "'text/markdown'" in content


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <sushi-md-html> <markdown.js>", file=sys.stderr)
        return 2

    binary, plugin_path = sys.argv[1], sys.argv[2]
    test_gfm_features(binary)
    test_file_and_utf8_bom(binary)
    test_empty_file_and_empty_stdin(binary)
    test_error_handling(binary)
    test_plugin_template_substituted(plugin_path)
    print("All renderer tests passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
