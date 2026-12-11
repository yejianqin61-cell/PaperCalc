import shlex
import tempfile
from pathlib import Path

import container

BUILD_VOLUME = "papercalc-gate-build"
LOG = "/tmp/swift-test.log"
EXECUTED_SOMETHING = "Executed [1-9][0-9]* tests?, with"


def prepare_command(source_dir="/src", work_dir="/work"):
    return (
        "set -o pipefail"
        f" && mkdir -p {shlex.quote(work_dir)}"
        f" && tar -C {shlex.quote(source_dir)} --exclude=./.git --exclude=./.build --exclude=./scripts/gate/.build -cf - . | tar -C {shlex.quote(work_dir)} -xf -"
        f" && cd {shlex.quote(work_dir)}"
        " && swift build --force-resolved-versions"
    )


def script(filters, source_dir="/src", work_dir="/work", log_file=LOG):
    selection = "".join(f" --filter {shlex.quote(pattern)}" for pattern in filters)
    test = f"swift test --force-resolved-versions{selection} 2>&1 | tee {shlex.quote(log_file)}"
    guard = (
        f"{{ grep -Eq {shlex.quote(EXECUTED_SOMETHING)} {shlex.quote(log_file)}"
        " || { echo 'swift: no test was executed, so nothing was checked'; false; }; }"
    )
    return f"{prepare_command(source_dir, work_dir)} && {test} && {guard}"


def run(repo, filters=()):
    if container.has_docker():
        mounts = ["-v", f"{repo}:/src:ro", "-v", f"{BUILD_VOLUME}:/work/.build"]
        return container.run("swift", [*mounts, container.IMAGE, "bash", "-c", script(filters)])
    if container.has_native_linux_swift():
        cache_root = Path.home() / ".cache" / "papercalc-gate"
        work = cache_root / "work"
        cache_build = cache_root / "build"
        cache_build.mkdir(parents=True, exist_ok=True)
        work.mkdir(parents=True, exist_ok=True)
        for child in list(work.iterdir()):
            if child.name == ".build":
                continue
            if child.is_symlink() or child.is_file():
                child.unlink()
            else:
                import shutil

                shutil.rmtree(child)
        build_link = work / ".build"
        if not build_link.exists():
            build_link.symlink_to(cache_build)
        with tempfile.TemporaryDirectory(prefix="papercalc-swift-log-", ignore_cleanup_errors=True) as temporary:
            command = script(
                filters,
                source_dir=Path(repo).as_posix(),
                work_dir=work.as_posix(),
                log_file=(Path(temporary) / "swift-test.log").as_posix(),
            )
            return container.run_shell("swift", command)
    return container.run("swift", [])
