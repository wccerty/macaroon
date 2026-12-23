"""Create a separate consumer of the unpacked module in CI's temporary directory."""

import re
from pathlib import Path


def examples(path):
    text = Path(path).read_text(encoding="utf-8")
    return re.findall(r"^```moonbit\n(.*?)^```$", text, re.MULTILINE | re.DOTALL)


def main():
    source = Path("src")
    module = (source / "moon.mod").read_text(encoding="utf-8")
    version = re.search(r'^version\s*=\s*"([^"]+)"', module, re.MULTILINE)[1]
    consumer = Path("consumer")
    consumer.mkdir()
    Path("moon.work").write_text('members = ["./src", "./consumer"]\n', encoding="utf-8")
    (consumer / "moon.mod").write_text(
        'name = "example/consumer"\n\n'
        f'import {{ "wccerty/macaroon@{version}", }}\n',
        encoding="utf-8",
    )
    imports, read_report = examples(source / "README.md")[:2]
    timed_report = examples(source / "docs/api.md")[0]
    if 'test "read report 7"' not in read_report or 'test "timed report"' not in timed_report:
        raise ValueError("Expected both report examples in the packaged documentation")
    (consumer / "moon.pkg").write_text(
        imports + '\nimport { "wccerty/macaroon/codec", "wccerty/macaroon/policy", } for "test"\n',
        encoding="utf-8",
    )
    (consumer / "report_test.mbt").write_text(read_report + "\n" + timed_report, encoding="utf-8")


if __name__ == "__main__":
    main()
