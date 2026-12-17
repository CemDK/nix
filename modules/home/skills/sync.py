import argparse
import json
import os
import shlex
import shutil
import subprocess
import sys
import tempfile


def run_git(args, cwd=None, timeout=120):
    subprocess.run(["git", *args], cwd=cwd, check=True, timeout=timeout)


def git_output(args, cwd, timeout=120):
    res = subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=True,
        capture_output=True,
        text=True,
        timeout=timeout,
    )
    return res.stdout.strip()


def error(msg):
    print(f"[agent-skills] ERROR: {msg}", file=sys.stderr)


def warn(msg):
    print(f"[agent-skills] Warning: {msg}", file=sys.stderr)


def is_sparse(repo_dir):
    res = subprocess.run(
        ["git", "config", "--local", "--bool", "core.sparseCheckout"],
        cwd=repo_dir,
        check=False,
        capture_output=True,
        text=True,
        timeout=30,
    )
    return res.returncode == 0 and res.stdout.strip() == "true"


def get_origin_url(repo_dir):
    res = subprocess.run(
        ["git", "config", "--local", "--get", "remote.origin.url"],
        cwd=repo_dir,
        check=False,
        capture_output=True,
        text=True,
        timeout=30,
    )
    return res.stdout.strip() if res.returncode == 0 and res.stdout.strip() else None


def get_sparse_list(repo_dir):
    if not is_sparse(repo_dir):
        return []
    try:
        return [
            line.strip().strip("/")
            for line in git_output(["sparse-checkout", "list"], repo_dir, timeout=30).splitlines()
            if line.strip()
        ]
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return None


def ensure_sparse(repo_dir, subdirs):
    if not subdirs:
        if is_sparse(repo_dir):
            run_git(["sparse-checkout", "disable"], cwd=repo_dir)
        return
    current = get_sparse_list(repo_dir)
    if current is None or sorted(current) != sorted(subdirs):
        run_git(["sparse-checkout", "set", *subdirs], cwd=repo_dir)


def missing_subdirs(repo_dir, subdirs):
    return [s for s in subdirs if not os.path.isdir(os.path.join(repo_dir, s))]


def clone_into_stage(cache_dir, name, repo_url, subdirs):
    stage_dir = tempfile.mkdtemp(dir=cache_dir, prefix=f".{name}-stage-")
    try:
        clone_args = ["clone", "--depth", "1"]
        if subdirs:
            clone_args += ["--filter=blob:none", "--sparse"]
        run_git([*clone_args, repo_url, stage_dir])
        ensure_sparse(stage_dir, subdirs)
        missing = missing_subdirs(stage_dir, subdirs)
        if missing:
            raise RuntimeError(
                f"{name}: subdir(s) missing upstream: {', '.join(missing)}. Fix 'subdirs' for this stack."
            )
    except BaseException:
        shutil.rmtree(stage_dir, ignore_errors=True)
        raise
    return stage_dir


def swap_repo_dir(cache_dir, name, repo_dir, stage_dir):
    backup_dir = None
    if os.path.lexists(repo_dir):
        backup_dir = tempfile.mkdtemp(dir=cache_dir, prefix=f".{name}-old-")
        os.rmdir(backup_dir)
        os.replace(repo_dir, backup_dir)
    try:
        os.replace(stage_dir, repo_dir)
    except BaseException:
        if backup_dir is not None and not os.path.lexists(repo_dir):
            os.replace(backup_dir, repo_dir)
        shutil.rmtree(stage_dir, ignore_errors=True)
        raise
    return backup_dir


def rollback_repo(repo_dir, before_sha, prev_sparse):
    if before_sha is not None:
        try:
            res = subprocess.run(
                ["git", "checkout", "--detach", before_sha],
                cwd=repo_dir,
                check=False,
                timeout=120,
            )
            if res.returncode != 0:
                warn(
                    f"rollback checkout to {before_sha[:7]} failed in {repo_dir} (rc={res.returncode})."
                )
        except subprocess.TimeoutExpired as exc:
            warn(f"rollback checkout timed out in {repo_dir}: {exc}")
    if prev_sparse is not None:
        try:
            ensure_sparse(repo_dir, prev_sparse)
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired) as exc:
            warn(f"rollback sparse-checkout restore failed in {repo_dir}: {exc}")


def run_rollbacks(rollback_log):
    for entry in reversed(rollback_log):
        kind = entry[0]
        if kind == "swap":
            _, repo_dir, backup_dir = entry
            if os.path.lexists(repo_dir):
                shutil.rmtree(repo_dir, ignore_errors=True)
            if backup_dir is not None and os.path.lexists(backup_dir):
                os.replace(backup_dir, repo_dir)
        elif kind == "checkout":
            _, repo_dir, before_sha, prev_sparse = entry
            rollback_repo(repo_dir, before_sha, prev_sparse)


def ensure_repo(cache_dir, name, stack, do_update, rollback_log, cleanup_dirs):
    repo_dir = os.path.join(cache_dir, name)
    repo_url = stack["repo"]
    subdirs = [s.strip("/") for s in stack.get("subdirs", []) if s.strip("/")]

    if not os.path.isdir(os.path.join(repo_dir, ".git")):
        print(f"[agent-skills] Cloning {name} from {repo_url}...")
        stage_dir = clone_into_stage(cache_dir, name, repo_url, subdirs)
        backup_dir = swap_repo_dir(cache_dir, name, repo_dir, stage_dir)
        rollback_log.append(("swap", repo_dir, backup_dir))
        if backup_dir is not None:
            cleanup_dirs.append(backup_dir)
    else:
        old_url = get_origin_url(repo_dir)
        if old_url != repo_url:
            print(f"[agent-skills] {name}: origin {old_url or '<missing>'} -> {repo_url}")
            stage_dir = clone_into_stage(cache_dir, name, repo_url, subdirs)
            new_head = git_output(["rev-parse", "--short", "HEAD"], stage_dir, timeout=30)
            backup_dir = swap_repo_dir(cache_dir, name, repo_dir, stage_dir)
            rollback_log.append(("swap", repo_dir, backup_dir))
            if backup_dir is not None:
                cleanup_dirs.append(backup_dir)
            print(f"[agent-skills] {name}: now at {new_head}")
        elif do_update:
            before_sha = git_output(["rev-parse", "HEAD"], repo_dir, timeout=30)
            prev_sparse = get_sparse_list(repo_dir)
            run_git(["fetch", "--depth", "1", "origin", "HEAD"], cwd=repo_dir)
            try:
                run_git(["checkout", "--detach", "FETCH_HEAD"], cwd=repo_dir)
                ensure_sparse(repo_dir, subdirs)
                missing = missing_subdirs(repo_dir, subdirs)
                if missing:
                    raise RuntimeError(
                        f"{name}: subdir(s) missing upstream: {', '.join(missing)}. Fix 'subdirs' for this stack."
                    )
            except BaseException:
                rollback_repo(repo_dir, before_sha, prev_sparse)
                raise
            after_sha = git_output(["rev-parse", "HEAD"], repo_dir, timeout=30)
            if before_sha != after_sha or prev_sparse is None or sorted(prev_sparse) != sorted(subdirs):
                rollback_log.append(("checkout", repo_dir, before_sha, prev_sparse))
            if before_sha == after_sha:
                print(f"[agent-skills] {name}: up to date ({after_sha[:7]})")
            else:
                print(f"[agent-skills] {name}: {before_sha[:7]} -> {after_sha[:7]}")
                pathspec = ["--", *subdirs] if subdirs else []
                subprocess.run(
                    ["git", "--no-pager", "diff", "--stat", f"{before_sha}..{after_sha}", *pathspec],
                    cwd=repo_dir,
                    check=False,
                    timeout=30,
                )
                review_cmd = " ".join(
                    shlex.quote(p)
                    for p in [
                        "git",
                        "-C",
                        repo_dir,
                        "diff",
                        f"{before_sha[:7]}..{after_sha[:7]}",
                        *pathspec,
                    ]
                )
                print(f"[agent-skills] Review diff: {review_cmd}")
        else:
            prev_sparse = get_sparse_list(repo_dir)
            try:
                ensure_sparse(repo_dir, subdirs)
                missing = missing_subdirs(repo_dir, subdirs)
                if missing:
                    raise RuntimeError(
                        f"{name}: subdir(s) missing: {', '.join(missing)}. "
                        f"Run 'make update-skills' if newly added upstream, or fix 'subdirs'."
                    )
            except BaseException:
                if prev_sparse is not None:
                    rollback_repo(repo_dir, None, prev_sparse)
                raise
            if prev_sparse is None or sorted(prev_sparse) != sorted(subdirs):
                rollback_log.append(("checkout", repo_dir, None, prev_sparse))

    return [os.path.join(repo_dir, s) for s in subdirs] if subdirs else [repo_dir]


def collect_skills(base_dirs):
    found = {}
    for base_dir in base_dirs:
        if not os.path.isdir(base_dir):
            warn(f"path does not exist ({base_dir}); skipping.")
            continue
        if os.path.isfile(os.path.join(base_dir, "SKILL.md")):
            name = os.path.basename(base_dir.rstrip("/"))
            found.setdefault(name, []).append(base_dir)
            continue
        for entry in sorted(os.listdir(base_dir)):
            cand = os.path.join(base_dir, entry)
            if os.path.isdir(cand) and os.path.isfile(os.path.join(cand, "SKILL.md")):
                found.setdefault(entry, []).append(cand)
    return found


def load_manifest(manifest_path):
    if not os.path.isfile(manifest_path):
        return {}
    try:
        with open(manifest_path) as f:
            raw = json.load(f)
    except (OSError, json.JSONDecodeError):
        return {}
    if not isinstance(raw, dict):
        return {}
    normalized = {}
    for target_dir, entries in raw.items():
        if isinstance(entries, dict):
            normalized[target_dir] = {
                str(k): (None if v is None else str(v)) for k, v in entries.items()
            }
        elif isinstance(entries, list):
            # Backwards compatibility with older name-only manifests (None = unknown prior target)
            normalized[target_dir] = {str(k): None for k in entries}
    return normalized


def write_manifest(manifest_path, data):
    manifest_dir = os.path.dirname(manifest_path)
    fd, tmp_path = tempfile.mkstemp(dir=manifest_dir, prefix=".managed-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w") as f:
            json.dump(data, f, indent=2)
            f.write("\n")
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, manifest_path)
    except BaseException:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)
        raise


def parse_args(argv):
    parser = argparse.ArgumentParser(
        prog="sync-agent-skills",
        description="Symlink the agent skills declared in modules/home/skills/default.nix into each target dir.",
    )
    parser.add_argument("config_path", help=argparse.SUPPRESS)
    parser.add_argument(
        "--update",
        action="store_true",
        help="fetch the latest upstream commit for already-cloned third-party repos",
    )
    return parser.parse_args(argv)


def is_under_root(path, root):
    norm_path = os.path.normpath(path)
    norm_root = os.path.normpath(root)
    return norm_path == norm_root or norm_path.startswith(norm_root + os.sep)


def is_managed_target(current_target, expected, managed_roots):
    if expected is not None:
        return current_target == expected
    return any(is_under_root(current_target, root) for root in managed_roots)


def owned_by_failed_stack(target_path, cache_dir, failed_stacks):
    return any(is_under_root(target_path, os.path.join(cache_dir, fs)) for fs in failed_stacks)


def check_target_dir(target_dir):
    if os.path.lexists(target_dir):
        return None if os.path.isdir(target_dir) else "target path is not a directory"
    cur = os.path.dirname(target_dir)
    while cur and cur != os.path.dirname(cur):
        if os.path.lexists(cur):
            return None if os.path.isdir(cur) else f"parent path is not a directory: {cur}"
        cur = os.path.dirname(cur)
    return None


def main():
    args = parse_args(sys.argv[1:])

    with open(args.config_path) as f:
        cfg = json.load(f)

    home_dir = cfg["homeDir"]
    cache_dir = cfg["cacheDir"]
    targets = [os.path.join(home_dir, t) for t in cfg["targets"]]
    stacks = cfg["stacks"]
    managed_roots = [cache_dir] + [stack["path"] for stack in stacks.values() if "path" in stack]

    os.makedirs(cache_dir, exist_ok=True)
    manifest_path = os.path.join(cache_dir, ".managed.json")

    resolved = {}  # exact_name -> (stack_name, src)
    case_index = {}  # casefolded_name -> [(stack_name, exact_name, src)]
    failed_stacks = []
    rollback_log = []
    cleanup_dirs = []

    for stack_name, stack in sorted(stacks.items()):
        if "repo" in stack:
            try:
                base_dirs = ensure_repo(
                    cache_dir, stack_name, stack, args.update, rollback_log, cleanup_dirs
                )
            except (subprocess.CalledProcessError, subprocess.TimeoutExpired, RuntimeError) as exc:
                detail = (
                    exc.stderr.strip()
                    if isinstance(exc, subprocess.CalledProcessError) and exc.stderr
                    else str(exc)
                )
                error(f"stack '{stack_name}' failed: {detail}")
                failed_stacks.append(stack_name)
                continue
        else:
            base_dirs = [stack["path"]]

        available = collect_skills(base_dirs)
        explicit = stack.get("skills")
        exclude = set(stack.get("exclude", []))
        names = list(explicit) if explicit is not None else sorted(available.keys())

        for name in names:
            if name in exclude:
                continue
            srcs = available.get(name)
            if not srcs:
                matched = next(
                    (
                        os.path.join(d, name)
                        for d in base_dirs
                        if os.path.isdir(os.path.join(d, name))
                    ),
                    None,
                )
                if matched is not None:
                    warn(f"{stack_name}/{name} has no SKILL.md at {matched}; skipping.")
                else:
                    warn(f"{stack_name}/{name} not found; skipping.")
                continue

            key = name.casefold()
            for src in srcs:
                case_index.setdefault(key, []).append((stack_name, name, src))
            resolved.setdefault(name, (stack_name, srcs[0]))

    collisions = {k: v for k, v in case_index.items() if len(v) > 1}
    if collisions:
        run_rollbacks(rollback_log)
        for _, entries in sorted(collisions.items()):
            names_seen = sorted({e[1] for e in entries})
            label = " / ".join(names_seen)
            sources = ", ".join(f"{s} ({p})" for s, _, p in entries)
            error(f"duplicate skill '{label}': {sources}. Exclude it from one stack.")
        sys.exit(1)

    prev_managed = load_manifest(manifest_path)

    conflicts = []
    for target_dir in targets:
        dir_err = check_target_dir(target_dir)
        if dir_err is not None:
            conflicts.append((target_dir, dir_err))
            continue
        managed_in_target = prev_managed.get(target_dir, {})
        managed_by_case = {k.casefold(): v for k, v in managed_in_target.items()}
        for name, (_, src) in sorted(resolved.items()):
            dest = os.path.join(target_dir, name)
            prior_expected = managed_in_target.get(name) or managed_by_case.get(name.casefold())
            if (
                failed_stacks
                and prior_expected is not None
                and prior_expected != src
                and owned_by_failed_stack(prior_expected, cache_dir, failed_stacks)
            ):
                conflicts.append((dest, f"owned by failed stack -> {prior_expected}"))
                continue
            if not os.path.lexists(dest):
                continue
            if not os.path.islink(dest):
                conflicts.append((dest, "not a symlink"))
                continue
            current_target = os.readlink(dest)
            if current_target == src:
                continue
            if failed_stacks and owned_by_failed_stack(current_target, cache_dir, failed_stacks):
                conflicts.append((dest, f"owned by failed stack -> {current_target}"))
                continue
            if name in managed_in_target:
                if is_managed_target(current_target, managed_in_target[name], managed_roots):
                    continue
            elif name.casefold() in managed_by_case:
                expected = managed_by_case[name.casefold()]
                if expected is not None and current_target == expected:
                    continue
            conflicts.append((dest, f"unmanaged symlink -> {current_target}"))

    if conflicts:
        run_rollbacks(rollback_log)
        error("refusing to overwrite existing paths:")
        for path, reason in conflicts:
            print(f"  - {path} ({reason})", file=sys.stderr)
        print("Move or remove them first, then re-run.", file=sys.stderr)
        sys.exit(1)

    resolved_cases = {n.casefold() for n in resolved}
    new_managed = {}
    for target_dir in targets:
        os.makedirs(target_dir, exist_ok=True)
        prev_entries = prev_managed.get(target_dir, {})
        target_manifest = {}

        if not failed_stacks:
            for orphan, expected in sorted(prev_entries.items()):
                if orphan in resolved:
                    continue
                dest = os.path.join(target_dir, orphan)
                if os.path.islink(dest) and is_managed_target(
                    os.readlink(dest), expected, managed_roots
                ):
                    os.unlink(dest)
        else:
            # Preserve prior entries for skills that may belong to failed stacks
            for name, expected in prev_entries.items():
                if name.casefold() not in resolved_cases:
                    target_manifest[name] = expected

        for name, (_, src) in sorted(resolved.items()):
            dest = os.path.join(target_dir, name)
            if os.path.islink(dest):
                if os.readlink(dest) != src:
                    os.unlink(dest)
                    os.symlink(src, dest)
            else:
                os.symlink(src, dest)
            target_manifest[name] = src

        new_managed[target_dir] = target_manifest

    if not failed_stacks:
        for removed_target in sorted(set(prev_managed) - set(targets)):
            for orphan, expected in sorted(prev_managed[removed_target].items()):
                dest = os.path.join(removed_target, orphan)
                if os.path.islink(dest) and is_managed_target(
                    os.readlink(dest), expected, managed_roots
                ):
                    os.unlink(dest)
    else:
        for removed_target in sorted(set(prev_managed) - set(targets)):
            new_managed[removed_target] = prev_managed[removed_target]

    write_manifest(manifest_path, new_managed)
    for backup_dir in cleanup_dirs:
        shutil.rmtree(backup_dir, ignore_errors=True)

    print(f"[agent-skills] Linked {len(resolved)} skills into {len(targets)} target dirs.")
    if failed_stacks:
        error(f"sync completed with failed stack(s): {', '.join(failed_stacks)} (orphan cleanup skipped).")
        sys.exit(1)


if __name__ == "__main__":
    main()
