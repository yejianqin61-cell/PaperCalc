import container

BUILD_VOLUME = "papercalc-gate-build"
SCRIPT = (
    "mkdir -p /work"
    " && tar -C /src --exclude=./.git --exclude=./.build --exclude=./scripts/gate/.build -cf - . | tar -C /work -xf -"
    " && cd /work"
    " && swift build --force-resolved-versions"
    " && swift test --force-resolved-versions"
)


def run(repo):
    mounts = ["-v", f"{repo}:/src:ro", "-v", f"{BUILD_VOLUME}:/work/.build"]
    return container.run("swift", [*mounts, container.IMAGE, "bash", "-c", SCRIPT])
