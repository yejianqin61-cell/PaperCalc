import shlex

import container

BUILD_VOLUME = "papercalc-gate-build"
LOG = "/tmp/swift-test.log"
EXECUTED_SOMETHING = "Executed [1-9][0-9]* tests?, with"
PREPARE = (
    "set -o pipefail"
    " && mkdir -p /work"
    " && tar -C /src --exclude=./.git --exclude=./.build --exclude=./scripts/gate/.build -cf - . | tar -C /work -xf -"
    " && cd /work"
    " && swift build --force-resolved-versions"
)


def script(filters):
    selection = "".join(f" --filter {shlex.quote(pattern)}" for pattern in filters)
    test = f"swift test --force-resolved-versions{selection} 2>&1 | tee {LOG}"
    guard = (
        f"{{ grep -Eq {shlex.quote(EXECUTED_SOMETHING)} {LOG}"
        " || { echo 'swift: no test was executed, so nothing was checked'; false; }; }"
    )
    return f"{PREPARE} && {test} && {guard}"


def run(repo, filters=()):
    mounts = ["-v", f"{repo}:/src:ro", "-v", f"{BUILD_VOLUME}:/work/.build"]
    return container.run("swift", [*mounts, container.IMAGE, "bash", "-c", script(filters)])
