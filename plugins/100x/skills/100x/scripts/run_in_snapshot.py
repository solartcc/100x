"""Run one agy brief against a private copy of the selected Git-visible files."""

import hashlib
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile

MAX_SNAPSHOT_FILES = 20_000
MAX_SNAPSHOT_BYTES = 512 * 1024 * 1024
MIN_FREE_BYTES = 64 * 1024 * 1024


def git(root, *args):
    return subprocess.check_output(["git", "--no-optional-locks", *args], cwd=root)


def git_state(root):
    # 仅暂存、切换版本等操作可能不改变工作目录中的文件内容。
    return git(root, "status", "--porcelain=v2", "--branch", "-z", "--", ".")


def source_files(root):
    paths = git(root, "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", ".")
    return {os.fsdecode(name) for name in paths.split(b"\0") if name}


def file_entries(root, names):
    checked_dirs = {root}
    for name in names:
        path = root / name
        # 工作区可能把原目录替换成了符号链接，不能沿链接复制目录外的文件。
        if path.parent not in checked_dirs:
            if path.parent.resolve() != path.parent:
                continue
            checked_dirs.add(path.parent)
        try:
            info = path.lstat()
        except (FileNotFoundError, NotADirectoryError):
            continue
        yield name, path, info


def snapshot_limit(root, names, temp):
    # 先按实际复制范围逐项检查。小文件按临时卷的分配单元估算，并为目录和元数据留出余量。
    free = shutil.disk_usage(temp).free
    block = (os.statvfs(temp).f_frsize if hasattr(os, "statvfs") else 0) or 4096
    count = size = allocated = 0
    for _, _, info in file_entries(root, names):
        if not stat.S_ISREG(info.st_mode):
            continue
        count += 1
        size += info.st_size
        if count > MAX_SNAPSHOT_FILES:
            return f"more than {MAX_SNAPSHOT_FILES:,} regular files"
        if size > MAX_SNAPSHOT_BYTES:
            return f"more than {MAX_SNAPSHOT_BYTES // (1024 * 1024)} MiB of regular files"
        allocated += ((info.st_size + block - 1) // block) * block
        if allocated + MIN_FREE_BYTES > free:
            return (f"insufficient temp space ({free:,} bytes free, "
                    f"need at least {allocated + MIN_FREE_BYTES:,} bytes including reserve)")
    return None


def fingerprint(root, names, copy_to=None):
    result = {}
    for name, path, info in file_entries(root, names):
        mode = info.st_mode
        if stat.S_ISLNK(mode):
            result[name] = (mode, os.readlink(path))
            continue
        if not stat.S_ISREG(mode):
            continue
        if copy_to is not None:
            dest = copy_to / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(path, dest)
            path = dest
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(block)
        result[name] = (mode, digest.digest())
    return result


def check_changes(label, before, after):
    changed = sorted(key for key in before.keys() | after.keys() if before.get(key) != after.get(key))
    if changed:
        print(f"Read-only violation in {label}: {changed[:10]!r} ({len(changed)} paths)", file=sys.stderr)
    return bool(changed)


def run(workdir, prompt_file, out_file, err_file, *command):
    source = Path(workdir).resolve(strict=True)
    repo = Path(os.fsdecode(git(source, "rev-parse", "--show-toplevel")).rstrip("\n")).resolve()
    prompt = Path(prompt_file).resolve(strict=True)
    outputs = [Path(name).resolve() for name in (out_file, err_file) if name]
    if len(set(outputs + [prompt])) != len(outputs) + 1:
        raise ValueError("Prompt and output paths must be distinct")
    for path in outputs:
        if path == repo or repo in path.parents or (path.exists() and path.stat().st_nlink > 1):
            raise ValueError("Use private output files outside the source repository")
    temp = Path(tempfile.gettempdir()).resolve()
    if temp == repo or repo in temp.parents:
        raise ValueError("TMPDIR must be outside the source repository")

    brief = prompt.read_text(encoding="utf-8").strip()
    if not brief:
        raise ValueError("Empty exploration prompt")
    if brief.startswith("/"):
        brief = "Read-only 100x exploration request:\n" + brief
    names = source_files(source)
    limit = snapshot_limit(source, names, temp)
    if limit:
        message = f"100X_SNAPSHOT_LIMIT: {limit}. Use native exploration or narrow --cwd.\n"
        sys.stderr.write(message)
        if err_file:
            Path(err_file).write_text(message, encoding="utf-8")
        return 2

    with tempfile.TemporaryDirectory(prefix="100x-agy-", dir=temp) as directory:
        snapshot = Path(directory)
        initial_state = git_state(source)
        before = fingerprint(source, names, snapshot)
        copied = {name: value for name, value in before.items() if stat.S_ISREG(value[0])}
        if not copied:
            raise ValueError("No Git-visible regular files in scope")
        env = dict(os.environ, PWD=directory, GIT_CEILING_DIRECTORIES=str(temp))
        env.pop("OLDPWD", None)
        # 延迟交付 stdout。即使 agy 超时或返回错误，也优先报告工作区变动。
        result = subprocess.run(
            [str(Path(command[0]).resolve()), *command[1:], "-p", brief],
            cwd=snapshot, env=env, stdin=subprocess.DEVNULL, capture_output=True,
        )
        try:
            original_changed = check_changes("source", before, fingerprint(source, source_files(source)))
            if git_state(source) != initial_state and not original_changed:
                print("Read-only violation: Git state changed in source", file=sys.stderr)
                original_changed = True
            names = (str(path.relative_to(snapshot)) for path in snapshot.rglob("*"))
            copy_changed = check_changes("snapshot", copied, fingerprint(snapshot, names))
        except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
            print(f"Cannot verify read-only integrity: {error}", file=sys.stderr)
            return 3
        if original_changed or copy_changed:
            print(f"Discarding agy result (exit {result.returncode}).", file=sys.stderr)
            return 3

    sys.stderr.buffer.write(result.stderr)
    if err_file:
        Path(err_file).write_bytes(result.stderr)
    if result.returncode:
        print(f"Error: local agy exited with code {result.returncode}.", file=sys.stderr)
        return result.returncode if result.returncode > 0 else 128 - result.returncode
    if out_file:
        Path(out_file).write_bytes(result.stdout)
    sys.stdout.buffer.write(result.stdout)
    return 0


if __name__ == "__main__":
    for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR"):
        os.environ.pop(key, None)
    try:
        sys.exit(run(*sys.argv[1:]))
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        print(f"Cannot run isolated exploration: {error}", file=sys.stderr)
        sys.exit(2)
