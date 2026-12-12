import shutil
import subprocess
import sys

IMAGE = "swift:6.0"


def has_docker():
    return shutil.which("docker") is not None


def has_native_linux_swift():
    return (
        sys.platform.startswith("linux")
        and shutil.which("bash") is not None
        and shutil.which("swift") is not None
        and shutil.which("swiftc") is not None
    )


def execute(command, rewrite=None, env=None):
    sys.stdout.flush()
    if rewrite is None:
        return subprocess.run(command, env=env).returncode == 0
    process = subprocess.Popen(
        command,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    for line in process.stdout:
        print(rewrite(line), end="", flush=True)
    return process.wait() == 0


def run(label, arguments, rewrite=None):
    docker = shutil.which("docker")
    if docker is None:
        print(f"{label}: neither docker nor native linux swift was found on PATH, so nothing was checked")
        return False
    return execute([docker, "run", "--rm", *arguments], rewrite=rewrite)


def run_shell(label, command, env=None, rewrite=None):
    if not has_native_linux_swift():
        print(f"{label}: neither docker nor native linux swift was found on PATH, so nothing was checked")
        return False
    bash = shutil.which("bash")
    return execute([bash, "-c", command], rewrite=rewrite, env=env)
