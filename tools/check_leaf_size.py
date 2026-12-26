from pathlib import Path

root = Path(__file__).resolve().parents[1]
app = root / "apps/flutter/app"
groups = [
    ("Leaf shell", 87924, sorted((app / "lib/ui/prototype").glob("*.dart"))),
    ("Agent feature", 50000, sorted((app / "lib/ui/agent").glob("*.dart"))),
    ("Tests and validation", 55000, [
        *sorted((app / "test").glob("leaf*test.dart")), Path(__file__),
        root / ".github/workflows/android-leaf-build.yml",
        root / ".github/workflows/leaf-agent-validate.yml",
        root / "tools/leaf_agent_codegen/Cargo.toml",
        root / "tools/leaf_agent_codegen/src/main.rs",
    ]),
]
failed = False
for label, limit, files in groups:
    size = sum(path.stat().st_size for path in files)
    print(f"{label}: {size} / {limit} bytes")
    failed |= size >= limit
if failed:
    raise SystemExit("Source budget reached; simplify before validation")
