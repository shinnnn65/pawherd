"""Build a combined package without placing private sources in the public checkout."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
content = root.parent / "pawherd-content"


def copy_files(source, destination, pattern):
    for path in source.rglob(pattern):
        target = destination / path.relative_to(source)
        if path.resolve() != path or target.exists():
            sys.exit(f"Unsafe or duplicate content file: {path.name}")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)


def assemble(package):
    for name in ("Package.swift", "LICENSE", "CHANGE.md"):
        shutil.copyfile(root / name, package / name)
    for name in ("Sources", "Tests", "scripts"):
        shutil.copytree(root / name, package / name)
    target = package / "Sources/PawHerd"
    copy_files(content / "Sources", target / "Official", "*.swift")
    copy_files(content / "Resources/Props", target / "Resources/Props", "*.png")
    if not (target / "Official/OfficialContent.swift").is_file():
        sys.exit("Missing official content provider")
    with (package / "LICENSE").open("a") as license_file:
        license_file.write("\nOfficial content\n" + (content / "LICENSE").read_text())


def main():
    release = sys.argv[1] == "release"
    env = dict(os.environ, SWIFT_BUILD_FLAGS="-Xswiftc -DPAWHERD_OFFICIAL")
    env.pop("SCRATCH_PATH", None)
    with TemporaryDirectory(prefix="pawherd-") as directory:
        package = Path(directory).resolve()
        assemble(package)
        if release:
            subprocess.run(["swift", "test", "-Xswiftc", "-DPAWHERD_OFFICIAL"],
                           cwd=package, env=env, check=True)
        script = "package-release.sh" if release else "build.sh"
        subprocess.run([f"./scripts/{script}"], cwd=package, env=env, check=True)
        output = root / "dist"
        output.mkdir(exist_ok=True)
        for item in (package / "dist").iterdir():
            target = output / item.name
            if item.is_dir():
                if target.exists():
                    shutil.rmtree(target)
                shutil.copytree(item, target, symlinks=True)
                subprocess.run(["codesign", "--verify", "--strict", target], check=True)
            else:
                shutil.copyfile(item, target)
            print(target)


if __name__ == "__main__":
    main()
