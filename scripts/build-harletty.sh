#!/usr/bin/env bash
# Clone and build the harletty offline Atmos/DTS:X decoder CLI.
# harletty is GPL-3.0-or-later; it is built locally, never vendored here.
set -euo pipefail
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${REPO_DIR}/.codecs"
mkdir -p "$WORK"
cd "$WORK"

if [ ! -d harletty-bridge ]; then
  git clone --depth 1 https://github.com/harletty/harletty-bridge.git
fi
cd harletty-bridge

# The workspace's realtime bridge plugins path-depend on a sibling Omniphony
# checkout (bridge_api) that isn't here. Trim the workspace to the offline CLI
# crates so `cargo build -p harletty` works standalone.
python3 - <<'PY'
import re, pathlib
p = pathlib.Path("Cargo.toml")
t = p.read_text()
cli = ["harletty", "eac3", "dca", "damf", "auro", "conceal"]
def arr(name):
    return f"{name} = [\n" + "\n".join(f'    "{c}",' for c in cli) + "\n]"
t = re.sub(r"members = \[[^\]]*\]", arr("members"), t, count=1)
t = re.sub(r"default-members = \[[^\]]*\]", arr("default-members"), t, count=1)
p.write_text(t)
print("trimmed workspace to CLI crates:", cli)
PY

cargo build -p harletty --release
echo "harletty built: $(pwd)/target/release/harletty"
"$PWD/target/release/harletty" --version