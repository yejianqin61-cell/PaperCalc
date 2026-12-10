import shutil
import subprocess
import sys

IMAGE = "swift:6.0"


def run(label, arguments, rewrite=None):
    docker = shutil.which("docker")
    if docker is None:
        print(f"{label}: docker was not found on PATH, so nothing was checked")
        return False
    sys.stdout.flush()
    if rewrite is None:
        return subprocess.run([docker, "run", "--rm", *arguments]).returncode == 0
    process = subprocess.Popen(
        [docker, "run", "--rm", *arguments],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    for line in process.stdout:
        print(rewrite(line), end="", flush=True)
    return process.wait() == 0
