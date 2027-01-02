#!/usr/bin/env python3
# Adapted from wurda-dictionary-ui 2.1.1 (MIT License, Copyright (c) 2026 Wurda contributors).
# Modified to make --inscription-ids optional and re-encode the release's thumbs/ as 160 px AVIF
# (different from wurda-dictionary-ui 2.1.1's 200 px crop from full photos).
"""Prepare a filtered offline inscription photo folder from the pinned release tar.

Shared by both apps. Uses the pinned Pillow version in requirements-photos.txt.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import io
import json
import os
import re
import shutil
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path
from typing import Any

from PIL import Image, features

ARCHIVE_URL = (
    "https://github.com/wurdanet/wurda-inscriptions/releases/download/"
    "photos-2026.12.28-2/wurda-inscription-photos-2026.12.28-2.tar"
)
ARCHIVE_FILENAME = "wurda-inscription-photos-2026.12.28-2.tar"
ARCHIVE_BYTES = 299_284_480
ARCHIVE_SHA256 = "79e67c6c17ea90637e9824a92a9dd85d390b3cdc0e7ed1d02d17a8cec3a0f42f"

ALLOWED_LICENCE_PATTERNS = (
    re.compile(r"^Public domain$"),
    re.compile(r"^Public Domain Mark 1\.0$"),
    re.compile(r"^CC0 1\.0$"),
    re.compile(r"^CC BY \d+\.\d+$"),
    re.compile(r"^CC BY-SA \d+\.\d+$"),
)


class PrepareError(RuntimeError):
    """Raised when archive verification, validation, encoding, or limits fail."""


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> tuple[int, str]:
    digest = hashlib.sha256()
    size = 0
    with path.open("rb") as handle:
        while chunk := handle.read(1024 * 1024):
            size += len(chunk)
            digest.update(chunk)
    return size, digest.hexdigest()


def is_allowed_licence(licence: str) -> bool:
    return any(pattern.match(licence) for pattern in ALLOWED_LICENCE_PATTERNS)


def is_safe_filename(name: str) -> bool:
    if not name or "/" in name or "\\" in name or name.startswith("."):
        return False
    return True


def is_https_url(url: Any) -> bool:
    return isinstance(url, str) and url.startswith("https://")


def download_archive(url: str, dest: Path, expected_bytes: int, expected_sha256: str) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists():
        size, digest = sha256_file(dest)
        if size == expected_bytes and digest == expected_sha256:
            print(f"ok (cached): {dest.name} ({size} bytes)")
            return
        print(f"warning: cached archive mismatch ({size} bytes, {digest}), re-downloading")
        dest.unlink()

    print(f"downloading: {url}")
    tmp = dest.with_suffix(dest.suffix + ".tmp")
    if tmp.exists():
        tmp.unlink()
    urllib.request.urlretrieve(url, tmp)
    size, digest = sha256_file(tmp)
    if size != expected_bytes:
        tmp.unlink(missing_ok=True)
        raise PrepareError(
            f"Archive size mismatch: got {size} bytes, expected {expected_bytes} bytes"
        )
    if digest != expected_sha256:
        tmp.unlink(missing_ok=True)
        raise PrepareError(
            f"Archive SHA-256 mismatch: got {digest}, expected {expected_sha256}"
        )
    tmp.replace(dest)
    print(f"verified: {dest.name} ({size} bytes, {digest})")


def verify_archive(path: Path, expected_bytes: int, expected_sha256: str) -> None:
    if not path.is_file():
        raise PrepareError(f"Archive not found: {path}")
    size, digest = sha256_file(path)
    if size != expected_bytes:
        raise PrepareError(
            f"Archive size mismatch: got {size} bytes, expected {expected_bytes} bytes"
        )
    if digest != expected_sha256:
        raise PrepareError(
            f"Archive SHA-256 mismatch: got {digest}, expected {expected_sha256}"
        )


def read_inscription_ids(path: Path) -> set[str]:
    if not path.is_file():
        raise PrepareError(f"Inscription IDs file not found: {path}")
    ids: set[str] = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        item = line.strip()
        if item and not item.startswith("#"):
            ids.add(item)
    if not ids:
        raise PrepareError(f"No inscription IDs found in {path}")
    return ids


def validate_photo_metadata(inscription_id: str, photo: dict[str, Any]) -> None:
    licence = photo.get("licence")
    if not isinstance(licence, str) or not is_allowed_licence(licence):
        raise PrepareError(
            f"{inscription_id}: disallowed licence {licence!r}"
        )
    for key in ("licence_url", "source_url"):
        if not is_https_url(photo.get(key)):
            raise PrepareError(
                f"{inscription_id}: invalid {key} {photo.get(key)!r}"
            )
    source_name = photo.get("source_name")
    if not isinstance(source_name, str) or not source_name.strip():
        raise PrepareError(f"{inscription_id}: missing source_name")
    changes = photo.get("changes")
    if not isinstance(changes, str) or not changes.strip():
        raise PrepareError(f"{inscription_id}: missing changes text")
    kind = photo.get("kind")
    if kind not in ("photo", "drawing", "copy"):
        raise PrepareError(f"{inscription_id}: invalid kind {kind!r}")


def _encode_one_avif(
    raw_bytes: bytes,
    max_dim: int,
    quality: int,
) -> tuple[bytes, int, int, bool]:
    with Image.open(io.BytesIO(raw_bytes)) as img:
        img.load()
        orig_w, orig_h = img.size
        has_alpha = img.mode in ("RGBA", "LA") or (
            img.mode == "P" and "transparency" in img.info
        )
        converted = img.convert("RGBA" if has_alpha else "RGB")
        resized = False
        if max(converted.size) > max_dim:
            converted.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
            resized = converted.size != (orig_w, orig_h)
        buf = io.BytesIO()
        converted.save(buf, format="AVIF", quality=quality)
        out_bytes = buf.getvalue()
        out_w, out_h = converted.size

    with Image.open(io.BytesIO(out_bytes)) as check:
        check.load()
        if check.size != (out_w, out_h):
            raise PrepareError(
                f"Encoded AVIF size mismatch: got {check.size}, expected {(out_w, out_h)}"
            )
    return out_bytes, out_w, out_h, resized


def _process_local_photo_task(
    task: tuple[str, str, bytes, str, int, int]
) -> tuple[str, str, bytes, int, int, str, bool]:
    inscription_id, src_file, raw_bytes, mode, max_dim, quality = task
    if mode == "copy":
        with Image.open(io.BytesIO(raw_bytes)) as img:
            img.load()
            out_w, out_h = img.size
        return inscription_id, src_file, raw_bytes, out_w, out_h, sha256_bytes(raw_bytes), False
    if mode == "avif":
        out_bytes, out_w, out_h, resized = _encode_one_avif(raw_bytes, max_dim, quality)
        out_name = f"{Path(src_file).stem}.avif"
        return inscription_id, out_name, out_bytes, out_w, out_h, sha256_bytes(out_bytes), resized
    raise PrepareError(f"Unsupported mode: {mode}")


def _updated_changes(original: str, mode: str, resized: bool) -> str:
    if mode == "copy":
        return original
    if original == "unchanged":
        return "resized" if resized else "re-encoded"
    return original


def _build_tar_member_map(tar: tarfile.TarFile) -> dict[str, tarfile.TarInfo]:
    members: dict[str, tarfile.TarInfo] = {}
    for info in tar.getmembers():
        if not info.isfile():
            continue
        norm = info.name
        while norm.startswith("./"):
            norm = norm[2:]
        if ".." in norm.split("/"):
            continue
        if "/" in norm and not norm.startswith("thumbs/"):
            continue
        if norm.startswith("thumbs/") and norm.count("/") != 1:
            continue
        members[norm] = info
    return members


def prepare_photos(
    *,
    archive_path: Path,
    inscription_ids: set[str] | None,
    out_dir: Path,
    mode: str,
    expected_photos: int | None,
    expected_inscriptions_with_photos: int | None,
    expected_links_only: int | None,
    expected_thumbs: int | None,
    max_bytes: int | None,
    max_dim: int,
    quality: int,
    workers: int,
    expected_archive_bytes: int = ARCHIVE_BYTES,
    expected_archive_sha256: str = ARCHIVE_SHA256,
) -> dict[str, Any]:
    if mode == "avif" and not features.check("avif"):
        raise PrepareError("Pillow in this environment does not have AVIF support enabled.")
    if mode == "copy" and not features.check("webp"):
        raise PrepareError("Pillow in this environment does not have WebP support enabled.")

    verify_archive(archive_path, expected_archive_bytes, expected_archive_sha256)

    with tarfile.open(archive_path, mode="r:*") as tar:
        member_map = _build_tar_member_map(tar)
        if "photos.json" not in member_map:
            raise PrepareError("Archive is missing photos.json")
        photos_json_file = tar.extractfile(member_map["photos.json"])
        if photos_json_file is None:
            raise PrepareError("Could not read photos.json from archive")
        index_data = json.loads(photos_json_file.read().decode("utf-8"))

        if index_data.get("format_version") != 1:
            raise PrepareError(
                f"Unsupported format_version: {index_data.get('format_version')!r}"
            )
        version = index_data.get("version")
        if not isinstance(version, str) or not version:
            raise PrepareError("Archive photos.json is missing version string")

        all_inscriptions: dict[str, Any] = index_data.get("inscriptions") or {}
        kept_inscriptions: dict[str, Any] = {}
        tasks: list[tuple[str, str, bytes, str, int, int]] = []
        task_refs: list[tuple[str, int, dict[str, Any]]] = []

        local_photo_count = 0
        remote_only_photo_count = 0
        inscriptions_with_local_photos = 0
        links_only_count = 0
        thumb_count = 0
        seen_output_files: set[str] = set()
        thumb_tasks: list[tuple[str, str, bytes, str, int, int]] = []
        thumb_refs: list[tuple[str, dict[str, Any]]] = []

        for ins_id in sorted(all_inscriptions.keys()):
            if inscription_ids is not None and ins_id not in inscription_ids:
                continue
            entry = all_inscriptions[ins_id]
            raw_photos = entry.get("photos") or []
            raw_thumb = entry.get("thumb")
            link = entry.get("link")

            new_photos: list[dict[str, Any]] = []
            has_local = False

            for p_idx, photo in enumerate(raw_photos):
                validate_photo_metadata(ins_id, photo)
                src_file = photo.get("file")
                new_photo = dict(photo)

                if src_file is None:
                    remote_url = photo.get("remote_url")
                    if not is_https_url(remote_url):
                        raise PrepareError(
                            f"{ins_id}: photo with file=null must have an https remote_url"
                        )
                    remote_only_photo_count += 1
                    new_photos.append(new_photo)
                    continue

                if not isinstance(src_file, str) or not is_safe_filename(src_file):
                    raise PrepareError(f"{ins_id}: unsafe file name {src_file!r}")
                if src_file not in member_map:
                    raise PrepareError(f"{ins_id}: missing file {src_file} in archive")

                extracted = tar.extractfile(member_map[src_file])
                if extracted is None:
                    raise PrepareError(f"{ins_id}: could not extract {src_file}")
                raw_bytes = extracted.read()

                expected_photo_sha = photo.get("sha256")
                if isinstance(expected_photo_sha, str) and expected_photo_sha:
                    actual_sha = sha256_bytes(raw_bytes)
                    if actual_sha != expected_photo_sha:
                        raise PrepareError(
                            f"{ins_id}: source file {src_file} SHA-256 mismatch "
                            f"(got {actual_sha}, expected {expected_photo_sha})"
                        )

                has_local = True
                local_photo_count += 1
                new_photos.append(new_photo)
                tasks.append((ins_id, src_file, raw_bytes, mode, max_dim, quality))
                task_refs.append((ins_id, len(new_photos) - 1, new_photo))

            new_thumb: dict[str, Any] | None = None
            if isinstance(raw_thumb, dict) and isinstance(raw_thumb.get("file"), str):
                thumb_file = raw_thumb["file"]
                if thumb_file.startswith("thumbs/") and thumb_file in member_map:
                    t_extracted = tar.extractfile(member_map[thumb_file])
                    if t_extracted is not None:
                        t_bytes = t_extracted.read()
                        expected_t_sha = raw_thumb.get("sha256")
                        if isinstance(expected_t_sha, str) and expected_t_sha:
                            actual_t_sha = sha256_bytes(t_bytes)
                            if actual_t_sha != expected_t_sha:
                                raise PrepareError(
                                    f"{ins_id}: thumb {thumb_file} SHA-256 mismatch "
                                    f"(got {actual_t_sha}, expected {expected_t_sha})"
                                )
                        new_thumb = dict(raw_thumb)
                        thumb_count += 1
                        thumb_tasks.append((ins_id, thumb_file, t_bytes, mode, 160, quality))
                        thumb_refs.append((ins_id, new_thumb))

            if has_local:
                inscriptions_with_local_photos += 1
            elif link is not None:
                if not is_https_url(link.get("url")) or not isinstance(link.get("label"), str) or not link["label"].strip():
                    raise PrepareError(f"{ins_id}: invalid link entry {link!r}")
                links_only_count += 1

            if new_photos or link is not None:
                item_obj: dict[str, Any] = {
                    "signum": entry["signum"],
                    "photos": new_photos,
                    "link": link,
                }
                if new_thumb is not None:
                    item_obj["thumb"] = new_thumb
                kept_inscriptions[ins_id] = item_obj

    if expected_photos is not None and local_photo_count != expected_photos:
        raise PrepareError(
            f"Photo count mismatch: got {local_photo_count}, expected {expected_photos}"
        )
    if (
        expected_inscriptions_with_photos is not None
        and inscriptions_with_local_photos != expected_inscriptions_with_photos
    ):
        raise PrepareError(
            f"Inscriptions-with-photos count mismatch: got {inscriptions_with_local_photos}, "
            f"expected {expected_inscriptions_with_photos}"
        )
    if expected_links_only is not None and links_only_count != expected_links_only:
        raise PrepareError(
            f"Links-only count mismatch: got {links_only_count}, expected {expected_links_only}"
        )
    if expected_thumbs is not None and thumb_count != expected_thumbs:
        raise PrepareError(
            f"Thumbnail count mismatch: got {thumb_count}, expected {expected_thumbs}"
        )

    out_dir.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".photos-tmp-", dir=out_dir.parent) as tmp_str:
        tmp_dir = Path(tmp_str)

        if workers > 1 and mode == "avif" and len(tasks) > 1:
            with concurrent.futures.ProcessPoolExecutor(max_workers=workers) as executor:
                results = list(executor.map(_process_local_photo_task, tasks))
        else:
            results = [_process_local_photo_task(t) for t in tasks]

        total_image_bytes = 0
        for (ins_id, _p_idx, new_photo), (res_id, out_name, out_bytes, out_w, out_h, out_sha, resized) in zip(
            task_refs, results
        ):
            assert ins_id == res_id
            if not is_safe_filename(out_name):
                raise PrepareError(f"{ins_id}: unsafe output filename {out_name!r}")
            if out_name in seen_output_files:
                raise PrepareError(f"Duplicate output filename: {out_name}")
            seen_output_files.add(out_name)

            dst = tmp_dir / out_name
            dst.write_bytes(out_bytes)
            total_image_bytes += len(out_bytes)

            new_photo["file"] = out_name
            new_photo["width"] = out_w
            new_photo["height"] = out_h
            new_photo["bytes"] = len(out_bytes)
            new_photo["sha256"] = out_sha
            new_photo["changes"] = _updated_changes(new_photo["changes"], mode, resized)

        if thumb_tasks:
            thumbs_out_dir = tmp_dir / "thumbs"
            thumbs_out_dir.mkdir(exist_ok=True)
            if workers > 1 and mode == "avif" and len(thumb_tasks) > 1:
                with concurrent.futures.ProcessPoolExecutor(max_workers=workers) as executor:
                    thumb_results = list(executor.map(_process_local_photo_task, thumb_tasks))
            else:
                thumb_results = [_process_local_photo_task(t) for t in thumb_tasks]

            for (ins_id, new_thumb), (res_id, out_name, out_bytes, _ow, _oh, out_sha, _res) in zip(
                thumb_refs, thumb_results
            ):
                assert ins_id == res_id
                # In copy mode, _process_local_photo_task returns the archive path "thumbs/<file>".
                base_name = Path(out_name).name
                if not is_safe_filename(base_name):
                    raise PrepareError(f"{ins_id}: unsafe thumb filename {out_name!r}")
                (thumbs_out_dir / base_name).write_bytes(out_bytes)
                total_image_bytes += len(out_bytes)
                new_thumb["file"] = f"thumbs/{base_name}"
                new_thumb["bytes"] = len(out_bytes)
                new_thumb["sha256"] = out_sha

        output_index = {
            "format_version": 1,
            "version": version,
            "counts": {
                "photos": local_photo_count,
                "inscriptions_with_photos": inscriptions_with_local_photos,
                "links": links_only_count,
                "remote_only": remote_only_photo_count,
                "thumbs": thumb_count,
            },
            "inscriptions": kept_inscriptions,
        }
        index_bytes = json.dumps(
            output_index, ensure_ascii=False, separators=(",", ":")
        ).encode("utf-8")
        (tmp_dir / "photos.json").write_bytes(index_bytes)
        total_bytes = total_image_bytes + len(index_bytes)

        if max_bytes is not None and total_bytes > max_bytes:
            raise PrepareError(
                f"Prepared Photos folder is {total_bytes} bytes "
                f"({total_bytes / 1_000_000:.2f} MB), exceeding limit of "
                f"{max_bytes} bytes ({max_bytes / 1_000_000:.2f} MB)"
            )

        backup_dir = None
        if out_dir.exists():
            backup_dir = out_dir.parent / f".photos-old-{os.getpid()}"
            if backup_dir.exists():
                shutil.rmtree(backup_dir)
            out_dir.rename(backup_dir)
        try:
            tmp_dir.rename(out_dir)
            # Recreate empty dir so TemporaryDirectory cleanup succeeds quietly.
            tmp_dir.mkdir(exist_ok=True)
        except Exception:
            if backup_dir is not None and backup_dir.exists() and not out_dir.exists():
                backup_dir.rename(out_dir)
            raise
        if backup_dir is not None and backup_dir.exists():
            shutil.rmtree(backup_dir)

    summary = {
        "version": version,
        "mode": mode,
        "photos": local_photo_count,
        "inscriptions_with_photos": inscriptions_with_local_photos,
        "links_only": links_only_count,
        "remote_only": remote_only_photo_count,
        "image_bytes": total_image_bytes,
        "index_bytes": len(index_bytes),
        "total_bytes": total_bytes,
    }
    print(
        f"Prepared {out_dir}: {local_photo_count} photos across "
        f"{inscriptions_with_local_photos} inscriptions, {links_only_count} link-only, "
        f"{remote_only_photo_count} remote-only refs, "
        f"{total_bytes} bytes ({total_bytes / 1_000_000:.2f} MB)"
    )
    return summary


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Filter and optionally transcode inscription photos for an offline app bundle."
    )
    parser.add_argument("--mode", choices=("copy", "avif"), required=True)
    parser.add_argument("--inscription-ids", type=Path, default=None)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument(
        "--archive-cache",
        type=Path,
        default=Path(".build/photos-archive"),
        help="Directory to store the downloaded tar archive.",
    )
    parser.add_argument(
        "--archive-path",
        type=Path,
        default=None,
        help="Use an existing local archive path (still verified by size and SHA-256).",
    )
    parser.add_argument("--expected-photos", type=int, default=None)
    parser.add_argument("--expected-inscriptions-with-photos", type=int, default=None)
    parser.add_argument("--expected-links-only", type=int, default=None)
    parser.add_argument("--expected-thumbs", type=int, default=None)
    parser.add_argument("--max-bytes", type=int, default=None)
    parser.add_argument("--max-dim", type=int, default=800)
    parser.add_argument("--quality", type=int, default=50)
    parser.add_argument(
        "--workers",
        type=int,
        default=max(1, min(os.cpu_count() or 1, 8)),
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        if args.archive_path is not None:
            archive_path = args.archive_path
            verify_archive(archive_path, ARCHIVE_BYTES, ARCHIVE_SHA256)
        else:
            archive_path = args.archive_cache / ARCHIVE_FILENAME
            download_archive(ARCHIVE_URL, archive_path, ARCHIVE_BYTES, ARCHIVE_SHA256)

        inscription_ids = read_inscription_ids(args.inscription_ids) if args.inscription_ids is not None else None
        prepare_photos(
            archive_path=archive_path,
            inscription_ids=inscription_ids,
            out_dir=args.out,
            mode=args.mode,
            expected_photos=args.expected_photos,
            expected_inscriptions_with_photos=args.expected_inscriptions_with_photos,
            expected_links_only=args.expected_links_only,
            expected_thumbs=args.expected_thumbs,
            max_bytes=args.max_bytes,
            max_dim=args.max_dim,
            quality=args.quality,
            workers=args.workers,
        )
        return 0
    except PrepareError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
