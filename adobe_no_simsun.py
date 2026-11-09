#!/usr/bin/env python3
"""
Patch Adobe Premiere Pro UIFramework.dll or merged executable, Adobe Media Encoder UIFramework.dll,
Adobe After Effects dvaui.dll, and Adobe Illustrator dvaai.dll so
native Chinese UI fonts are not initialized as SimSun.

The patch is semantic rather than address-only:
  * find the Chinese SimSun initializer or string assignment
  * store the requested ASCII font family in a PE cave or dedicated section
  * redirect only the Chinese font source or assignment

Run from an elevated shell when patching under Program Files.
"""

from __future__ import annotations

import argparse
import ctypes
import datetime as _dt
import os
import shutil
import struct
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Optional


# ---------------------------------------------------------------------------
# Product metadata and binary patch constants

DEFAULT_FONT = "Microsoft YaHei UI"
TARGET_DLL = "UIFramework.dll"
PREMIERE_EXE = "Adobe Premiere Pro.exe"
AFTER_EFFECTS_DVAUI = "dvaui.dll"
ILLUSTRATOR_EXE = "Illustrator.exe"
ILLUSTRATOR_DVAAI = "dvaai.dll"
PE_TARGET_NAMES = {
    PREMIERE_EXE.lower(),
    TARGET_DLL.lower(),
    AFTER_EFFECTS_DVAUI.lower(),
    ILLUSTRATOR_EXE.lower(),
    ILLUSTRATOR_DVAAI.lower(),
}
AFTER_EFFECTS_DICTIONARY = "after_effects_zh_CN.dat"
AFTER_EFFECTS_DVAUI_RELPATHS = (
    r"Support Files\dvaui.dll",
    r"dvaui.dll",
)
ILLUSTRATOR_DVAAI_RELPATHS = (
    r"Support Files\Contents\Windows\dvaai.dll",
    r"Contents\Windows\dvaai.dll",
    r"dvaai.dll",
)
PATCH_MARKER = b"adobe-no-simsun\0"
FONT_SECTION_NAME = ".asfont"

LEA_RDX_REL32 = b"\x48\x8D\x15"
LEA_RCX_REL32 = b"\x48\x8D\x0D"
MOV_R8D_IMM32 = b"\x41\xB8"
COMMON_FUNCTION_PROLOGUES = (b"\x48\x83\xEC\x28", b"\x40\x53\x48\x83")
SECTION_CAVE_FILL_BYTES = (0x00, 0xCC, 0x90)

IMAGE_SCN_MEM_DISCARDABLE = 0x02000000
IMAGE_SCN_MEM_EXECUTE = 0x20000000
IMAGE_SCN_MEM_READ = 0x40000000
IMAGE_SCN_MEM_WRITE = 0x80000000


@dataclass(frozen=True)
class ProductSpec:
    key: str
    display_name: str
    registry_tokens: tuple[str, ...]
    folder_globs: tuple[str, ...]
    exe_names: tuple[str, ...]
    target_name: str
    target_relpaths: tuple[str, ...]


PRODUCTS: dict[str, ProductSpec] = {
    "premiere": ProductSpec(
        key="premiere",
        display_name="Adobe Premiere Pro",
        registry_tokens=("Adobe Premiere Pro",),
        folder_globs=("Adobe Premiere Pro*",),
        exe_names=("Adobe Premiere Pro.exe",),
        target_name=TARGET_DLL,
        target_relpaths=(TARGET_DLL, PREMIERE_EXE),
    ),
    "media-encoder": ProductSpec(
        key="media-encoder",
        display_name="Adobe Media Encoder",
        registry_tokens=("Adobe Media Encoder",),
        folder_globs=("Adobe Media Encoder*",),
        exe_names=("Adobe Media Encoder.exe",),
        target_name=TARGET_DLL,
        target_relpaths=(TARGET_DLL,),
    ),
    "after-effects": ProductSpec(
        key="after-effects",
        display_name="Adobe After Effects",
        registry_tokens=("Adobe After Effects",),
        folder_globs=("Adobe After Effects*",),
        exe_names=("AfterFX.exe",),
        target_name=AFTER_EFFECTS_DVAUI,
        target_relpaths=AFTER_EFFECTS_DVAUI_RELPATHS,
    ),
    "illustrator": ProductSpec(
        key="illustrator",
        display_name="Adobe Illustrator",
        registry_tokens=("Adobe Illustrator",),
        folder_globs=("Adobe Illustrator*",),
        exe_names=(ILLUSTRATOR_EXE,),
        target_name=ILLUSTRATOR_DVAAI,
        target_relpaths=ILLUSTRATOR_DVAAI_RELPATHS,
    ),
}


class PatchError(RuntimeError):
    pass


# ---------------------------------------------------------------------------
# PE structures and instruction helpers

@dataclass
class Section:
    name: str
    virtual_size: int
    virtual_address: int
    raw_size: int
    raw_ptr: int
    characteristics: int
    header_offset: int

    @property
    def readable(self) -> bool:
        return bool(self.characteristics & IMAGE_SCN_MEM_READ)

    @property
    def executable(self) -> bool:
        return bool(self.characteristics & IMAGE_SCN_MEM_EXECUTE)

    @property
    def writable(self) -> bool:
        return bool(self.characteristics & IMAGE_SCN_MEM_WRITE)

    @property
    def discardable(self) -> bool:
        return bool(self.characteristics & IMAGE_SCN_MEM_DISCARDABLE)

    def contains_rva(self, rva: int, include_raw_slack: bool = False) -> bool:
        size = self.virtual_size
        if include_raw_slack:
            size = max(size, self.raw_size)
        return self.virtual_address <= rva < self.virtual_address + size

    def rva_to_offset(self, rva: int, include_raw_slack: bool = False) -> Optional[int]:
        if not self.contains_rva(rva, include_raw_slack=include_raw_slack):
            return None
        delta = rva - self.virtual_address
        if delta >= self.raw_size:
            return None
        return self.raw_ptr + delta

    def offset_to_rva(self, offset: int) -> Optional[int]:
        if self.raw_ptr <= offset < self.raw_ptr + self.raw_size:
            return self.virtual_address + (offset - self.raw_ptr)
        return None


@dataclass
class InitCandidate:
    kind: str
    lea_rdx_off: int
    mov_r8_off: int
    lea_rcx_off: int
    source_va: int
    source_off: int
    global_va: int
    font_name: str
    score: int
    ascii_assign_off: Optional[int] = None
    assign_call_off: Optional[int] = None
    copy_assign_va: Optional[int] = None

    @property
    def marker_offset(self) -> int:
        return self.source_off + len(self.font_bytes) + 1

    @property
    def font_bytes(self) -> bytes:
        return self.font_name.encode("ascii")

    @property
    def reusable_payload_capacity(self) -> int:
        return len(self.font_bytes) + 1 + len(PATCH_MARKER)

    @property
    def reusable(self) -> bool:
        return self.kind == "existing-adobe-no-simsun"


@dataclass
class Cave:
    section: Section
    offset: int
    va: int
    capacity: int
    extends_virtual_size: bool
    description: str


@dataclass
class DvaaiLocaleFontCandidate:
    kind: str
    label: str
    lea_rdx_off: int
    mov_r8_off: int
    source_va: int
    source_off: int
    font_name: str
    score: int


@dataclass(frozen=True)
class FontPatchPayload:
    font: str
    font_bytes: bytes
    payload: bytes

    @classmethod
    def from_font(cls, font: str) -> "FontPatchPayload":
        font_bytes = validate_font_name(font)
        return cls(font=font, font_bytes=font_bytes, payload=font_bytes + b"\0" + PATCH_MARKER)


@dataclass(frozen=True)
class PatchResult:
    changed: bool
    backup_required: bool
    data: bytes | bytearray
    log: list[str]


class PEImage:
    def __init__(self, data: bytes | bytearray) -> None:
        self.data = bytearray(data)
        if self.data[:2] != b"MZ":
            raise PatchError("Not a PE file: missing MZ header")
        self.pe_offset = self.u32(0x3C)
        if self.data[self.pe_offset : self.pe_offset + 4] != b"PE\0\0":
            raise PatchError("Not a PE file: missing PE signature")

        self.coff_offset = self.pe_offset + 4
        self.machine = self.u16(self.coff_offset)
        self.section_count = self.u16(self.coff_offset + 2)
        self.optional_size = self.u16(self.coff_offset + 16)
        self.optional_offset = self.coff_offset + 20
        self.optional_magic = self.u16(self.optional_offset)
        if self.optional_magic == 0x20B:
            self.is_pe64 = True
            self.image_base = self.u64(self.optional_offset + 24)
        elif self.optional_magic == 0x10B:
            self.is_pe64 = False
            self.image_base = self.u32(self.optional_offset + 28)
        else:
            raise PatchError(f"Unsupported PE optional header magic: 0x{self.optional_magic:x}")

        self.section_alignment = self.u32(self.optional_offset + 32)
        self.file_alignment = self.u32(self.optional_offset + 36)
        self.size_of_image_offset = self.optional_offset + 56
        self.sections_offset = self.optional_offset + self.optional_size
        self.sections: list[Section] = []
        for index in range(self.section_count):
            off = self.sections_offset + index * 40
            name = bytes(self.data[off : off + 8]).rstrip(b"\0").decode("ascii", "replace")
            virtual_size, virtual_address, raw_size, raw_ptr = struct.unpack_from(
                "<IIII", self.data, off + 8
            )
            characteristics = self.u32(off + 36)
            self.sections.append(
                Section(
                    name=name,
                    virtual_size=virtual_size,
                    virtual_address=virtual_address,
                    raw_size=raw_size,
                    raw_ptr=raw_ptr,
                    characteristics=characteristics,
                    header_offset=off,
                )
            )

    def u16(self, off: int) -> int:
        return struct.unpack_from("<H", self.data, off)[0]

    def u32(self, off: int) -> int:
        return struct.unpack_from("<I", self.data, off)[0]

    def u64(self, off: int) -> int:
        return struct.unpack_from("<Q", self.data, off)[0]

    def put_u32(self, off: int, value: int) -> None:
        struct.pack_into("<I", self.data, off, value)

    def put_i32(self, off: int, value: int) -> None:
        if not -(2**31) <= value < 2**31:
            raise PatchError(f"RIP-relative target is out of range: {value}")
        struct.pack_into("<i", self.data, off, value)

    def va_to_rva(self, va: int) -> int:
        return va - self.image_base

    def rva_to_va(self, rva: int) -> int:
        return self.image_base + rva

    def rva_to_offset(self, rva: int, include_raw_slack: bool = False) -> Optional[int]:
        for section in self.sections:
            off = section.rva_to_offset(rva, include_raw_slack=include_raw_slack)
            if off is not None:
                return off
        return None

    def va_to_offset(self, va: int, include_raw_slack: bool = False) -> Optional[int]:
        return self.rva_to_offset(self.va_to_rva(va), include_raw_slack=include_raw_slack)

    def offset_to_va(self, offset: int) -> Optional[int]:
        for section in self.sections:
            rva = section.offset_to_rva(offset)
            if rva is not None:
                return self.rva_to_va(rva)
        return None

    def section_for_offset(self, offset: int) -> Optional[Section]:
        for section in self.sections:
            if section.raw_ptr <= offset < section.raw_ptr + section.raw_size:
                return section
        return None

    def section_for_va(self, va: int, include_raw_slack: bool = False) -> Optional[Section]:
        rva = self.va_to_rva(va)
        for section in self.sections:
            if section.contains_rva(rva, include_raw_slack=include_raw_slack):
                return section
        return None

    def executable_sections(self) -> list[Section]:
        return [
            s
            for s in self.sections
            if s.raw_size and s.executable and s.readable and not s.discardable
        ]

    def readable_sections(self) -> list[Section]:
        return [
            s
            for s in self.sections
            if s.raw_size and s.readable and not s.discardable
        ]

    def align_up(self, value: int, alignment: int) -> int:
        return (value + alignment - 1) // alignment * alignment

    def refresh_size_of_image(self) -> None:
        size = 0
        for section in self.sections:
            end = section.virtual_address + self.align_up(
                max(section.virtual_size, section.raw_size), self.section_alignment
            )
            size = max(size, end)
        self.put_u32(self.size_of_image_offset, size)

    def write_section_virtual_size(self, section: Section, new_size: int) -> None:
        if new_size <= section.virtual_size:
            return
        section.virtual_size = new_size
        self.put_u32(section.header_offset + 8, new_size)
        self.refresh_size_of_image()

    def find_all(self, needle: bytes) -> Iterable[int]:
        start = 0
        while True:
            pos = self.data.find(needle, start)
            if pos == -1:
                return
            yield pos
            start = pos + 1

    def read_c_string(self, off: int, max_len: int = 512) -> bytes:
        end = off
        limit = min(len(self.data), off + max_len)
        while end < limit and self.data[end] != 0:
            end += 1
        if end >= limit:
            raise PatchError(f"Unterminated string at file offset 0x{off:x}")
        return bytes(self.data[off:end])

    def rel32_target(self, instr_off: int, opcode_len: int) -> int:
        instr_va = self.offset_to_va(instr_off)
        if instr_va is None:
            raise PatchError(f"Instruction offset 0x{instr_off:x} is not in a PE section")
        rel = struct.unpack_from("<i", self.data, instr_off + opcode_len)[0]
        return instr_va + opcode_len + 4 + rel

    def write_lea_rdx_target(self, lea_off: int, target_va: int) -> None:
        instr_va = self.offset_to_va(lea_off)
        if instr_va is None:
            raise PatchError(f"LEA offset 0x{lea_off:x} is not in a PE section")
        self.data[lea_off : lea_off + 3] = LEA_RDX_REL32
        self.put_i32(lea_off + 3, target_va - (instr_va + 7))

    def lea_rdx_refs(self) -> Iterable[int]:
        for section in self.executable_sections():
            begin = section.raw_ptr
            end = section.raw_ptr + section.raw_size
            pos = begin
            while True:
                pos = self.data.find(LEA_RDX_REL32, pos, end)
                if pos == -1:
                    break
                yield pos
                pos += 1

    def count_lea_xrefs_to_va(self, target_va: int) -> int:
        count = 0
        for section in self.executable_sections():
            begin = section.raw_ptr
            end = section.raw_ptr + section.raw_size
            offset = begin
            while offset < end - 7:
                opcode = bytes(self.data[offset : offset + 3])
                if opcode in (LEA_RDX_REL32, LEA_RCX_REL32):
                    try:
                        if self.rel32_target(offset, 3) == target_va:
                            count += 1
                    except PatchError:
                        pass
                    offset += 7
                else:
                    offset += 1
        return count


# ---------------------------------------------------------------------------
# Generic SimSun initializer discovery

def candidate_from_lea(pea: PEImage, lea_off: int, expected_source_va: int) -> Optional[InitCandidate]:
    if lea_off < 6:
        return None
    if bytes(pea.data[lea_off - 6 : lea_off - 4]) != MOV_R8D_IMM32:
        return None
    if bytes(pea.data[lea_off : lea_off + 3]) != LEA_RDX_REL32:
        return None
    if pea.rel32_target(lea_off, 3) != expected_source_va:
        return None

    lea_rcx_off = lea_off + 7
    if bytes(pea.data[lea_rcx_off : lea_rcx_off + 3]) != LEA_RCX_REL32:
        return None
    global_va = pea.rel32_target(lea_rcx_off, 3)
    global_section = pea.section_for_va(global_va, include_raw_slack=True)
    if global_section is None or not global_section.writable:
        return None

    source_off = pea.va_to_offset(expected_source_va, include_raw_slack=True)
    if source_off is None:
        return None

    score = 10
    xrefs = pea.count_lea_xrefs_to_va(global_va)
    if xrefs >= 2:
        score += 20
    if bytes(pea.data[lea_off - 10 : lea_off - 6]) in COMMON_FUNCTION_PROLOGUES:
        score += 2

    try:
        font = pea.read_c_string(source_off).decode("ascii")
    except UnicodeDecodeError:
        font = "<non-ascii>"

    return InitCandidate(
        kind="source-string",
        lea_rdx_off=lea_off,
        mov_r8_off=lea_off - 6,
        lea_rcx_off=lea_rcx_off,
        source_va=expected_source_va,
        source_off=source_off,
        global_va=global_va,
        font_name=font,
        score=score,
    )


def find_lea_rdx_refs(pea: PEImage) -> Iterable[int]:
    yield from pea.lea_rdx_refs()


def find_original_candidates(pea: PEImage) -> list[InitCandidate]:
    candidates: list[InitCandidate] = []
    for simsun_off in pea.find_all(b"SimSun\0"):
        simsun_va = pea.offset_to_va(simsun_off)
        if simsun_va is None:
            continue
        for lea_off in find_lea_rdx_refs(pea):
            try:
                candidate = candidate_from_lea(pea, lea_off, simsun_va)
            except PatchError:
                continue
            if candidate is None:
                continue
            old_len = pea.u32(candidate.mov_r8_off + 2)
            if old_len == 6:
                candidate.kind = "original-simsun"
                candidate.score += 50
            candidates.append(candidate)
    return candidates


def find_marker_candidates(pea: PEImage) -> list[InitCandidate]:
    candidates: list[InitCandidate] = []
    for lea_off in find_lea_rdx_refs(pea):
        if lea_off < 6 or bytes(pea.data[lea_off - 6 : lea_off - 4]) != MOV_R8D_IMM32:
            continue
        try:
            source_va = pea.rel32_target(lea_off, 3)
        except PatchError:
            continue
        source_off = pea.va_to_offset(source_va, include_raw_slack=True)
        if source_off is None:
            continue
        try:
            current = pea.read_c_string(source_off, max_len=512)
        except PatchError:
            continue
        marker_off = source_off + len(current) + 1
        if bytes(pea.data[marker_off : marker_off + len(PATCH_MARKER)]) != PATCH_MARKER:
            continue
        candidate = candidate_from_lea(pea, lea_off, source_va)
        if candidate is None:
            continue
        candidate.kind = "existing-adobe-no-simsun"
        candidate.score += 80
        candidates.append(candidate)
    return candidates


# ---------------------------------------------------------------------------
# Illustrator dvaai.dll zh_CN mapping discovery

def _dvaai_lea_candidate(
    pea: PEImage,
    lea_off: int,
    expected_source_va: int,
    label: str,
    expected_len: Optional[int] = None,
) -> Optional[DvaaiLocaleFontCandidate]:
    if lea_off < 6:
        return None
    if bytes(pea.data[lea_off - 6 : lea_off - 4]) != MOV_R8D_IMM32:
        return None
    if bytes(pea.data[lea_off : lea_off + 3]) != LEA_RDX_REL32:
        return None
    if pea.rel32_target(lea_off, 3) != expected_source_va:
        return None
    old_len = pea.u32(lea_off - 4)
    if expected_len is not None and old_len != expected_len:
        return None
    source_off = pea.va_to_offset(expected_source_va, include_raw_slack=True)
    if source_off is None:
        return None
    try:
        font_name = pea.read_c_string(source_off).decode("ascii")
    except UnicodeDecodeError:
        font_name = "<non-ascii>"
    return DvaaiLocaleFontCandidate(
        kind="source-string",
        label=label,
        lea_rdx_off=lea_off,
        mov_r8_off=lea_off - 6,
        source_va=expected_source_va,
        source_off=source_off,
        font_name=font_name,
        score=10,
    )


def _has_nearby_zh_cn_mapping(pea: PEImage, lea_off: int, zh_cn_va: int) -> bool:
    begin = lea_off
    end = min(len(pea.data), lea_off + 0x140)
    pos = begin
    while True:
        pos = pea.data.find(LEA_RDX_REL32, pos, end)
        if pos == -1:
            return False
        try:
            if pea.rel32_target(pos, 3) == zh_cn_va:
                return (
                    pos >= 6
                    and bytes(pea.data[pos - 6 : pos - 4]) == MOV_R8D_IMM32
                    and pea.u32(pos - 4) == 5
                )
        except PatchError:
            pass
        pos += 1


def find_dvaai_locale_original_candidates(pea: PEImage) -> list[DvaaiLocaleFontCandidate]:
    zh_offsets = list(pea.find_all(b"zh_CN\0"))
    if not zh_offsets:
        return []
    zh_vas = {pea.offset_to_va(off) for off in zh_offsets}
    zh_vas.discard(None)
    if not zh_vas:
        return []

    wanted = (
        ("gb18030", b"SimSun-18030\0", 12),
        ("default", b"SimSun\0", 6),
    )
    candidates: list[DvaaiLocaleFontCandidate] = []
    lea_refs = list(find_lea_rdx_refs(pea))
    for label, needle, expected_len in wanted:
        for source_off in pea.find_all(needle):
            source_va = pea.offset_to_va(source_off)
            if source_va is None:
                continue
            for lea_off in lea_refs:
                try:
                    candidate = _dvaai_lea_candidate(
                        pea, lea_off, source_va, label, expected_len=expected_len
                    )
                except PatchError:
                    continue
                if candidate is None:
                    continue
                if any(_has_nearby_zh_cn_mapping(pea, lea_off, zh_va) for zh_va in zh_vas):
                    candidate.kind = "illustrator-dvaai-original"
                    candidate.score += 80
                    candidates.append(candidate)
    return candidates


def find_dvaai_locale_marker_candidates(pea: PEImage) -> list[DvaaiLocaleFontCandidate]:
    zh_offsets = list(pea.find_all(b"zh_CN\0"))
    if not zh_offsets:
        return []
    zh_vas = {pea.offset_to_va(off) for off in zh_offsets}
    zh_vas.discard(None)
    if not zh_vas:
        return []

    candidates: list[DvaaiLocaleFontCandidate] = []
    for lea_off in find_lea_rdx_refs(pea):
        if lea_off < 6 or bytes(pea.data[lea_off - 6 : lea_off - 4]) != MOV_R8D_IMM32:
            continue
        try:
            source_va = pea.rel32_target(lea_off, 3)
        except PatchError:
            continue
        source_off = pea.va_to_offset(source_va, include_raw_slack=True)
        if source_off is None:
            continue
        try:
            current = pea.read_c_string(source_off, max_len=512)
        except PatchError:
            continue
        marker_off = source_off + len(current) + 1
        if bytes(pea.data[marker_off : marker_off + len(PATCH_MARKER)]) != PATCH_MARKER:
            continue
        if not any(_has_nearby_zh_cn_mapping(pea, lea_off, zh_va) for zh_va in zh_vas):
            continue
        try:
            font_name = current.decode("ascii")
        except UnicodeDecodeError:
            font_name = "<non-ascii>"
        candidates.append(
            DvaaiLocaleFontCandidate(
                kind="illustrator-dvaai-existing",
                label="",
                lea_rdx_off=lea_off,
                mov_r8_off=lea_off - 6,
                source_va=source_va,
                source_off=source_off,
                font_name=font_name,
                score=90,
            )
        )

    ordered = sorted(candidates, key=lambda c: c.lea_rdx_off)
    if len(ordered) >= 2:
        ordered[0].label = "gb18030"
        ordered[1].label = "default"
        return ordered[:2]
    if len(ordered) == 1:
        current_length = pea.u32(ordered[0].mov_r8_off + 2)
        ordered[0].label = "default" if current_length == 6 else "gb18030"
    return ordered


# ---------------------------------------------------------------------------
# Patch planning and binary writing

def choose_dvaai_locale_candidates(
    candidates: list[DvaaiLocaleFontCandidate],
) -> list[DvaaiLocaleFontCandidate]:
    if not candidates:
        raise PatchError(
            "Could not find the Illustrator dvaai.dll zh_CN font mapping. "
            "This version may already be patched or uses a different font path."
        )
    best_by_label: dict[str, DvaaiLocaleFontCandidate] = {}
    for candidate in sorted(candidates, key=lambda c: c.score, reverse=True):
        best_by_label.setdefault(candidate.label, candidate)
    missing = {"gb18030", "default"} - set(best_by_label)
    if missing:
        labels = ", ".join(sorted(best_by_label))
        raise PatchError(
            f"Found incomplete Illustrator dvaai.dll font mapping ({labels}); "
            "refusing to patch only part of the zh_CN mapping."
        )
    return [best_by_label["gb18030"], best_by_label["default"]]


def choose_candidate(candidates: list[InitCandidate], index: Optional[int]) -> InitCandidate:
    if not candidates:
        raise PatchError(
            "Could not find the SimSun initializer. "
            "This version may already be patched or uses a different font path."
        )
    candidates = sorted(candidates, key=lambda c: c.score, reverse=True)
    if index is not None:
        if index < 0 or index >= len(candidates):
            raise PatchError(f"Candidate index out of range: {index}")
        return candidates[index]
    if len(candidates) >= 2 and candidates[0].score == candidates[1].score:
        lines = ["Multiple equally likely candidates were found:"]
        for i, c in enumerate(candidates):
            lines.append(
                f"  [{i}] kind={c.kind} font={c.font_name!r} "
                f"lea=0x{c.lea_rdx_off:x} global=0x{c.global_va:x} score={c.score}"
            )
        lines.append("Re-run with --candidate-index N.")
        raise PatchError("\n".join(lines))
    return candidates[0]


def find_cave(pea: PEImage, payload_len: int, preferred_existing: Optional[InitCandidate] = None) -> Cave:
    if preferred_existing and preferred_existing.reusable:
        if payload_len <= preferred_existing.reusable_payload_capacity:
            section = pea.section_for_offset(preferred_existing.source_off)
            if section is not None:
                return Cave(
                    section=section,
                    offset=preferred_existing.source_off,
                    va=preferred_existing.source_va,
                    capacity=preferred_existing.reusable_payload_capacity,
                    extends_virtual_size=False,
                    description=f"reuse existing patch area at marker 0x{preferred_existing.marker_offset:x}",
                )

    sections = pea.executable_sections() + [
        s for s in pea.readable_sections() if not s.executable and s.name not in {".reloc"}
    ]

    # Prefer tail slack: it is the least likely to be reachable code/data.
    for section in sections:
        used = min(section.virtual_size, section.raw_size)
        slack = section.raw_size - used
        if slack >= payload_len:
            off = section.raw_ptr + used
            if all(b in SECTION_CAVE_FILL_BYTES for b in pea.data[off : off + payload_len]):
                return Cave(
                    section=section,
                    offset=off,
                    va=pea.rva_to_va(section.virtual_address + used),
                    capacity=slack,
                    extends_virtual_size=True,
                    description=f"tail slack in {section.name}",
                )

    # Fallback to an internal run of padding bytes in executable/readable sections.
    for section in sections:
        begin = section.raw_ptr
        mapped_size = min(section.raw_size, max(section.virtual_size, 1))
        end = begin + mapped_size
        pos = begin
        while pos < end:
            b = pea.data[pos]
            if b not in SECTION_CAVE_FILL_BYTES:
                pos += 1
                continue
            run_start = pos
            while pos < end and pea.data[pos] == b:
                pos += 1
            if pos - run_start >= payload_len:
                rva = section.virtual_address + (run_start - section.raw_ptr)
                return Cave(
                    section=section,
                    offset=run_start,
                    va=pea.rva_to_va(rva),
                    capacity=pos - run_start,
                    extends_virtual_size=False,
                    description=f"padding run in {section.name}",
                )

    raise PatchError(
        f"Could not find a safe section cave for {payload_len} bytes. "
        "Try a shorter ASCII font family name."
    )


def validate_font_name(font: str) -> bytes:
    font = font.strip()
    if not font:
        raise PatchError("Font name cannot be empty")
    try:
        encoded = font.encode("ascii")
    except UnicodeEncodeError as exc:
        raise PatchError(
            "This patch point calls AsciiToUTF16, so the font family name must be ASCII. "
            "Use the English family name, e.g. 'Microsoft YaHei UI', not a localized name."
        ) from exc
    if b"\0" in encoded:
        raise PatchError("Font name cannot contain NUL bytes")
    if len(encoded) > 240:
        raise PatchError("Font name is unusually long; refusing to patch")
    return encoded


def write_payload_to_cave(pea: PEImage, cave: Cave, payload: bytes) -> None:
    pea.data[cave.offset : cave.offset + len(payload)] = payload
    if cave.capacity > len(payload):
        pea.data[cave.offset + len(payload) : cave.offset + cave.capacity] = b"\0" * (
            cave.capacity - len(payload)
        )
    if cave.extends_virtual_size:
        new_virtual_size = (cave.offset - cave.section.raw_ptr) + len(payload)
        pea.write_section_virtual_size(cave.section, new_virtual_size)


def redirect_ascii_source(
    pea: PEImage,
    mov_r8_off: int,
    lea_rdx_off: int,
    payload: FontPatchPayload,
    source_va: int,
) -> None:
    pea.data[mov_r8_off : mov_r8_off + 2] = MOV_R8D_IMM32
    pea.put_u32(mov_r8_off + 2, len(payload.font_bytes))
    pea.write_lea_rdx_target(lea_rdx_off, source_va)


def verify_ascii_source(
    pea: PEImage,
    mov_r8_off: int,
    lea_rdx_off: int,
    payload: FontPatchPayload,
    context: str,
) -> None:
    patched_len = pea.u32(mov_r8_off + 2)
    patched_va = pea.rel32_target(lea_rdx_off, 3)
    patched_off = pea.va_to_offset(patched_va, include_raw_slack=True)
    if patched_len != len(payload.font_bytes) or patched_off is None:
        raise PatchError(f"Internal verification failed after {context}")
    if bytes(pea.data[patched_off : patched_off + len(payload.font_bytes)]) != payload.font_bytes:
        raise PatchError(f"Patched {context} does not point to the requested font")


def patch_image(data: bytes, font: str, candidate_index: Optional[int] = None) -> PatchResult:
    payload = FontPatchPayload.from_font(font)
    pea = PEImage(data)

    candidates = find_original_candidates(pea)
    if not candidates:
        candidates = find_marker_candidates(pea)
    candidate = choose_candidate(candidates, index=candidate_index)

    if candidate.kind == "existing-adobe-no-simsun" and candidate.font_name == font:
        return PatchResult(
            changed=False,
            backup_required=False,
            data=pea.data,
            log=[
                "Already patched.",
                f"Current font: {candidate.font_name}",
                f"Initializer LEA file offset: 0x{candidate.lea_rdx_off:x}",
            ],
        )

    backup_required = not candidate.reusable
    cave = find_cave(pea, len(payload.payload), preferred_existing=candidate)
    write_payload_to_cave(pea, cave, payload.payload)
    redirect_ascii_source(pea, candidate.mov_r8_off, candidate.lea_rdx_off, payload, cave.va)
    verify_ascii_source(pea, candidate.mov_r8_off, candidate.lea_rdx_off, payload, "patch")

    log = [
        "Patch plan:",
        f"  previous source: {candidate.font_name!r} ({candidate.kind})",
        f"  new font: {payload.font!r}",
        f"  initializer LEA file offset: 0x{candidate.lea_rdx_off:x}",
        f"  initializer global VA: 0x{candidate.global_va:x}",
        f"  string cave: {cave.description}, file offset 0x{cave.offset:x}, VA 0x{cave.va:x}",
    ]
    if cave.extends_virtual_size:
        log.append(
            f"  extended {cave.section.name} VirtualSize to 0x{cave.section.virtual_size:x}"
        )
    return PatchResult(
        changed=True,
        backup_required=backup_required,
        data=pea.data,
        log=log,
    )


def string_assignment_call(pea: PEImage, lea: int) -> Optional[int]:
    local = lea + 7
    local_sizes = {b"\x48\x8d\x4d": 4, b"\x48\x8d\x8d": 7,
                   b"\x48\x8d\x4c\x24": 5, b"\x48\x8d\x8c\x24": 8}
    size = next((size for op, size in local_sizes.items() if pea.data[local:local+len(op)] == op), None)
    if size is None:
        return None
    call = local + size
    return call if call + 5 <= len(pea.data) and pea.data[call] == 0xe8 else None


def find_premiere_theme_candidate(pea: PEImage) -> InitCandidate:
    """Find only the SimSun assignment; locale neighbors and layout may vary."""
    simsun_object = b"SimSun".ljust(16, b"\0") + struct.pack("<QQ", 6, 15)
    originals = {pea.offset_to_va(off) for off in pea.find_all(simsun_object)}
    markers = [pea.offset_to_va(off) for off in pea.find_all(PATCH_MARKER)]
    markers = [va for va in markers if va is not None]
    ascii_head = bytes.fromhex("45 33 c0 48 8b c2")

    def branch_targets(off: int, opcode: int) -> set[int]:
        targets = set()
        for pos in range(off, min(off + 64, len(pea.data) - 4)):
            if pea.data[pos] == opcode:
                va = pea.rel32_target(pos, 1)
                section = pea.section_for_va(va)
                if section is not None and section.executable:
                    targets.add(va)
        return targets

    matches: list[InitCandidate] = []
    for lea in pea.lea_rdx_refs():
        source_va = pea.rel32_target(lea, 3)
        original = source_va in originals
        if not original and not any(1 < marker - source_va <= 241 for marker in markers):
            continue
        source_off = pea.va_to_offset(source_va)
        if source_off is None:
            continue
        try:
            font_bytes = pea.read_c_string(source_off, 241)
            font = font_bytes.decode("ascii")
        except (PatchError, UnicodeDecodeError):
            continue
        patched = (pea.data[source_off+len(font_bytes)+1:source_off+len(font_bytes)+1+len(PATCH_MARKER)] == PATCH_MARKER)
        if not original and not patched:
            continue
        # Accept RBP/RSP locals with either 8-bit or 32-bit displacement.
        call = string_assignment_call(pea, lea)
        if call is None:
            continue
        assign_off = pea.va_to_offset(pea.rel32_target(call, 1))
        if assign_off is None:
            continue
        if patched and not original:
            ascii_offsets = [assign_off] if pea.data[assign_off:assign_off+6] == ascii_head and branch_targets(assign_off, 0xe9) else []
        else:
            # The overload must forward to the same assignment routine. Do not
            # depend on its full prologue, padding, or a fixed +0x30 location.
            copy_targets = branch_targets(assign_off, 0xe8)
            ascii_offsets = []
            for pos in range(max(0, assign_off-256), min(assign_off+256, len(pea.data)-64)):
                if pea.data[pos:pos+6] == ascii_head and copy_targets & branch_targets(pos, 0xe9):
                    ascii_offsets.append(pos)
        if len(ascii_offsets) != 1:
            continue
        matches.append(InitCandidate(
            kind="original-simsun" if original else "existing-adobe-no-simsun",
            lea_rdx_off=lea, mov_r8_off=-1, ascii_assign_off=ascii_offsets[0],
            assign_call_off=call, lea_rcx_off=lea+7, source_va=source_va,
            source_off=source_off, global_va=source_va, font_name=font, score=100,
        ))
    if len(matches) != 1:
        raise PatchError(f"Expected one Premiere Chinese font assignment, found {len(matches)}; refusing an ambiguous patch.")
    return matches[0]


def patch_premiere_exe(data: bytes, font: str) -> PatchResult:
    payload = FontPatchPayload.from_font(font)
    pea = PEImage(data)
    candidate = find_premiere_theme_candidate(pea)
    if candidate.reusable and candidate.font_name == payload.font:
        return PatchResult(False, False, pea.data, ["Already patched.", f"Current font: {payload.font}"])
    cave = find_cave(pea, len(payload.payload), preferred_existing=candidate)
    pea.data[cave.offset:cave.offset+len(payload.payload)] = payload.payload
    if cave.extends_virtual_size:
        pea.write_section_virtual_size(cave.section, cave.offset-cave.section.raw_ptr+len(payload.payload))
    pea.write_lea_rdx_target(candidate.lea_rdx_off, cave.va)
    call = candidate.assign_call_off
    call_va = pea.offset_to_va(call)
    ascii_va = pea.offset_to_va(candidate.ascii_assign_off)
    pea.put_i32(call+1, ascii_va - (call_va+5))
    verified = find_premiere_theme_candidate(pea)
    if not verified.reusable or verified.font_name != payload.font:
        raise PatchError("Merged Premiere Theme patch verification failed")
    return PatchResult(True, not candidate.reusable, pea.data, [
        "Patch plan: merged Premiere Chinese Theme branch",
        f"  previous source: {candidate.font_name!r}", f"  new font: {payload.font!r}",
        f"  Chinese branch LEA file offset: 0x{candidate.lea_rdx_off:x}",
        f"  string cave: {cave.description}, file offset 0x{cave.offset:x}",
    ])


def find_ui_framework_string_candidate(pea: PEImage) -> Optional[InitCandidate]:
    """The newer AME DLL copies a SimSun std::string instead of initializing it."""
    object_bytes = b"SimSun".ljust(16, b"\0") + struct.pack("<QQ", 6, 15)
    originals = {pea.offset_to_va(off) for off in pea.find_all(object_bytes)}
    matches = []
    for lea in pea.lea_rdx_refs():
        global_va = pea.rel32_target(lea, 3)
        if global_va not in originals:
            continue
        call = string_assignment_call(pea, lea)
        if call is None:
            continue
        copy_va = pea.rel32_target(call, 1)
        section = pea.section_for_va(copy_va)
        if section is None or not section.executable:
            continue
        source_va = global_va
        source_off = pea.va_to_offset(source_va)
        kind = "original-simsun"
        if section.name == FONT_SECTION_NAME:
            stub = pea.va_to_offset(copy_va)
            if (stub is None or pea.data[stub:stub+3] != LEA_RDX_REL32
                    or pea.data[stub+7:stub+10] != b"\x48\x89\x15"
                    or pea.data[stub+14:stub+17] != LEA_RDX_REL32
                    or pea.data[stub+21] != 0xe9):
                raise PatchError("Unrecognized font adapter in .asfont")
            source_va = pea.rel32_target(stub, 3)
            source_off = pea.va_to_offset(source_va)
            if source_off != section.raw_ptr:
                raise PatchError("Invalid font adapter source")
            font_bytes = pea.read_c_string(source_off, 241)
            if pea.data[source_off+len(font_bytes)+1:source_off+len(font_bytes)+1+len(PATCH_MARKER)] != PATCH_MARKER:
                raise PatchError("Missing font adapter marker")
            copy_va = pea.rel32_target(stub+21, 1)
            kind = "existing-adobe-no-simsun"
        matches.append(InitCandidate(
            kind=kind, lea_rdx_off=lea, mov_r8_off=-1, lea_rcx_off=lea+7,
            assign_call_off=call, copy_assign_va=copy_va,
            source_va=source_va, source_off=source_off, global_va=global_va,
            font_name=pea.read_c_string(source_off, 241).decode("ascii"), score=100,
        ))
    if len(matches) > 1:
        raise PatchError("Multiple Chinese string assignments found; refusing an ambiguous patch")
    return matches[0] if matches else None


def patch_ui_framework(data: bytes, font: str) -> PatchResult:
    payload = FontPatchPayload.from_font(font)
    pea = PEImage(data)
    candidate = find_ui_framework_string_candidate(pea)
    if candidate is None:
        return patch_image(data, font)
    if candidate.reusable and candidate.font_name == payload.font:
        return PatchResult(False, False, pea.data, ["Already patched.", f"Current font: {payload.font}"])
    section = next((s for s in pea.sections if s.name == FONT_SECTION_NAME), None)
    if section is None:
        # A dedicated section keeps the font object writable without using live
        # zero-initialized globals as padding. Its leaf adapter makes a tail call,
        # so it needs neither a stack frame nor new unwind/relocation records.
        header = pea.sections_offset + pea.section_count * 40
        first_raw = min(s.raw_ptr for s in pea.sections if s.raw_size)
        if header + 40 > first_raw:
            raise PatchError("No room for a font section header")
        raw_ptr = pea.align_up(len(pea.data), pea.file_alignment)
        rva = pea.align_up(max(s.virtual_address+max(s.virtual_size, s.raw_size) for s in pea.sections), pea.section_alignment)
        raw_size = pea.align_up(512, pea.file_alignment)
        section = Section(FONT_SECTION_NAME, 512, rva, raw_size, raw_ptr, 0xe0000020, header)
        pea.data.extend(b"\0" * (raw_ptr+raw_size-len(pea.data)))
        pea.data[header:header+40] = struct.pack("<8sIIIIIIHHI", FONT_SECTION_NAME.encode(), 512, rva, raw_size, raw_ptr, 0, 0, 0, 0, section.characteristics)
        pea.section_count += 1
        struct.pack_into("<H", pea.data, pea.coff_offset+2, pea.section_count)
        pea.sections.append(section)
        pea.put_u32(pea.optional_offset+4, pea.u32(pea.optional_offset+4)+raw_size)
        pea.put_u32(pea.optional_offset+60, max(pea.u32(pea.optional_offset+60), pea.align_up(header+40, pea.file_alignment)))
        pea.refresh_size_of_image()
    elif not candidate.reusable:
        raise PatchError("An unrelated .asfont section already exists")
    if not (pea.is_pe64 and pea.machine == 0x8664 and section.raw_size >= 512 and section.virtual_size >= 512):
        raise PatchError("The font adapter requires an x64 PE section with 512 mapped bytes")
    base = section.raw_ptr
    font_va = pea.offset_to_va(base)
    object_va = pea.offset_to_va(base+448)
    stub_va = pea.offset_to_va(base+480)
    pea.data[base:base+512] = b"\0" * 512
    pea.data[base:base+len(payload.payload)] = payload.payload
    struct.pack_into("<QQQQ", pea.data, base+448, 0, 0, len(payload.font_bytes), max(16, len(payload.font_bytes)))
    stub = base+480
    pea.data[stub:stub+26] = LEA_RDX_REL32 + b"\0"*4 + b"\x48\x89\x15" + b"\0"*4 + LEA_RDX_REL32 + b"\0"*4 + b"\xe9" + b"\0"*4
    pea.put_i32(stub+3, font_va-(stub_va+7))
    pea.put_i32(stub+10, object_va-(stub_va+14))
    pea.put_i32(stub+17, object_va-(stub_va+21))
    pea.put_i32(stub+22, candidate.copy_assign_va-(stub_va+26))
    call_va = pea.offset_to_va(candidate.assign_call_off)
    pea.put_i32(candidate.assign_call_off+1, stub_va-(call_va+5))
    verified = find_ui_framework_string_candidate(pea)
    if verified is None or not verified.reusable or verified.font_name != payload.font:
        raise PatchError("UIFramework Chinese string patch verification failed")
    return PatchResult(True, not candidate.reusable, pea.data, [
        "Patch plan: UIFramework Chinese string assignment",
        f"  previous source: {candidate.font_name!r}", f"  new font: {payload.font!r}",
        f"  Chinese CALL file offset: 0x{candidate.assign_call_off:x}",
        f"  font section: {section.name}, file offset 0x{base:x}",
    ])


def patch_illustrator_dvaai(data: bytes, font: str) -> PatchResult:
    payload = FontPatchPayload.from_font(font)
    pea = PEImage(data)

    candidates = find_dvaai_locale_original_candidates(pea)
    if not candidates:
        candidates = find_dvaai_locale_marker_candidates(pea)
    selected = choose_dvaai_locale_candidates(candidates)

    if all(c.kind == "illustrator-dvaai-existing" and c.font_name == font for c in selected):
        return PatchResult(
            changed=False,
            backup_required=False,
            data=pea.data,
            log=[
                "Already patched.",
                f"Current font: {font}",
                "Illustrator dvaai.dll zh_CN font mapping:",
                *(
                    f"  {c.label}: LEA file offset 0x{c.lea_rdx_off:x}"
                    for c in selected
                ),
            ],
        )

    backup_required = not any(c.kind == "illustrator-dvaai-existing" for c in selected)
    cave = find_cave(pea, len(payload.payload))
    write_payload_to_cave(pea, cave, payload.payload)

    for candidate in selected:
        redirect_ascii_source(pea, candidate.mov_r8_off, candidate.lea_rdx_off, payload, cave.va)

    for candidate in selected:
        verify_ascii_source(
            pea,
            candidate.mov_r8_off,
            candidate.lea_rdx_off,
            payload,
            "Illustrator dvaai.dll patch",
        )

    old = ", ".join(f"{c.label}={c.font_name!r}" for c in selected)
    log = [
        "Illustrator dvaai.dll zh_CN font mapping patch:",
        f"  previous sources: {old}",
        f"  new font: {payload.font!r}",
        *(
            f"  {c.label} LEA file offset: 0x{c.lea_rdx_off:x}"
            for c in selected
        ),
        f"  string cave: {cave.description}, file offset 0x{cave.offset:x}, VA 0x{cave.va:x}",
    ]
    if cave.extends_virtual_size:
        log.append(
            f"  extended {cave.section.name} VirtualSize to 0x{cave.section.virtual_size:x}"
        )
    return PatchResult(
        changed=True,
        backup_required=backup_required,
        data=pea.data,
        log=log,
    )


def patch_after_effects_dictionary(data: bytes, font: str) -> PatchResult:
    validate_font_name(font)
    raise PatchError(
        "After Effects zh_CN dictionary patching is disabled. "
        "Dictionaries\\zh_CN is a signed UCF package (mimetype + META-INF\\signatures.xml); "
        "editing after_effects_zh_CN.dat invalidates the package signature and can trigger "
        "After Effects licensing/language error 19 at startup. Restore the original "
        "dictionary file and patch After Effects through --after-effects-path / dvaui.dll instead."
    )


# ---------------------------------------------------------------------------
# Installation discovery and target resolution

def is_admin() -> bool:
    if os.name != "nt":
        return os.geteuid() == 0 if hasattr(os, "geteuid") else False
    try:
        return bool(ctypes.windll.shell32.IsUserAnAdmin())
    except Exception:
        return False


def selected_product_keys(product: str) -> tuple[str, ...]:
    if product == "all":
        return tuple(PRODUCTS.keys())
    if product not in PRODUCTS:
        raise PatchError(f"Unsupported product: {product}")
    return (product,)


def process_is_running(image_name: str) -> bool:
    if os.name != "nt":
        return False
    try:
        result = subprocess.run(
            ["tasklist", "/FI", f"IMAGENAME eq {image_name}"],
            capture_output=True,
            text=True,
            timeout=5,
        )
    except Exception:
        return False
    return image_name in result.stdout


def infer_product_keys_for_target(target: Path) -> tuple[str, ...]:
    text = str(target).lower()
    inferred: list[str] = []
    for key, spec in PRODUCTS.items():
        tokens = spec.registry_tokens + spec.exe_names
        if target.name.lower() == spec.target_name.lower():
            inferred.append(key)
            continue
        if any(token.lower() in text for token in tokens):
            inferred.append(key)
            continue
        if any((target.parent / exe_name).exists() for exe_name in spec.exe_names):
            inferred.append(key)
    return tuple(inferred) or tuple(PRODUCTS.keys())


def running_products_for_target(target: Path) -> list[str]:
    running: list[str] = []
    for key in infer_product_keys_for_target(target):
        spec = PRODUCTS[key]
        if any(process_is_running(exe_name) for exe_name in spec.exe_names):
            running.append(spec.display_name)
    return running


def registry_uninstall_roots(winreg: object) -> tuple[tuple[object, str], ...]:
    return (
        (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"),
        (
            winreg.HKEY_LOCAL_MACHINE,
            r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
        ),
    )


def registry_value(key: object, names: Iterable[str]) -> Optional[str]:
    try:
        import winreg
    except ImportError:
        return None

    for name in names:
        try:
            return str(winreg.QueryValueEx(key, name)[0])
        except OSError:
            pass
    return None


def registry_install_path(key: object) -> Optional[Path]:
    location = registry_value(key, ("InstallLocation", "InstallDir", "DisplayIcon"))
    if not location:
        return None
    path = Path(location.strip('"'))
    return path.parent if path.is_file() else path


def matching_product_specs(display_name: str, specs: Iterable[ProductSpec]) -> list[ProductSpec]:
    return [
        spec
        for spec in specs
        if any(token in display_name for token in spec.registry_tokens)
    ]


def registry_install_locations(product_keys: Iterable[str]) -> list[Path]:
    if os.name != "nt":
        return []
    try:
        import winreg
    except ImportError:
        return []

    specs = [PRODUCTS[key] for key in product_keys]
    found: list[Path] = []
    for root, subkey in registry_uninstall_roots(winreg):
        try:
            key = winreg.OpenKey(root, subkey)
        except OSError:
            continue
        with key:
            for i in range(0, winreg.QueryInfoKey(key)[0]):
                try:
                    child_name = winreg.EnumKey(key, i)
                    child = winreg.OpenKey(key, child_name)
                except OSError:
                    continue
                with child:
                    display_name = registry_value(child, ("DisplayName",))
                    if display_name is None:
                        continue
                    matched_specs = matching_product_specs(display_name, specs)
                    if not matched_specs:
                        continue
                    path = registry_install_path(child)
                    if path is None:
                        continue
                    for spec in matched_specs:
                        if product_target_exists(path, spec):
                            found.append(path)
                            break
    return found


def product_target_candidates(base: Path, spec: ProductSpec) -> list[Path]:
    candidates: list[Path] = []
    if base.is_file():
        if spec.key == "premiere" and base.name.lower() == PREMIERE_EXE.lower() and not (base.parent / TARGET_DLL).exists():
            return [base]
        if base.name.lower() == spec.target_name.lower():
            return [base]
        if base.name.lower() in {name.lower() for name in spec.exe_names}:
            base = base.parent
        else:
            return []
    if base.is_dir():
        candidates.extend(base / relpath for relpath in spec.target_relpaths)
    return candidates


def product_target_exists(base: Path, spec: ProductSpec) -> bool:
    return any(candidate.exists() for candidate in product_target_candidates(base, spec))


def common_install_locations(product_keys: Iterable[str]) -> list[Path]:
    roots = [
        Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "Adobe",
        Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Adobe",
    ]
    specs = [PRODUCTS[key] for key in product_keys]
    found: list[Path] = []
    for root in roots:
        if not root.exists():
            continue
        for spec in specs:
            for pattern in spec.folder_globs:
                for child in root.glob(pattern):
                    if child.is_dir() and product_target_exists(child, spec):
                        found.append(child)
    return found


def normalize_target_path(path: Path, product_keys: Optional[Iterable[str]] = None) -> Path:
    path = path.expanduser()
    specs = [PRODUCTS[key] for key in (tuple(product_keys) if product_keys else PRODUCTS.keys())]
    if path.is_file():
        for spec in specs:
            if path.name.lower() == spec.target_name.lower():
                return path
        for spec in specs:
            for candidate in product_target_candidates(path, spec):
                if candidate.exists():
                    return candidate
    if path.is_dir():
        for spec in specs:
            for candidate in product_target_candidates(path, spec):
                if candidate.exists():
                    return candidate
    expected = ", ".join(sorted({spec.target_name for spec in specs}))
    raise PatchError(f"Could not find supported target ({expected}) at: {path}")


def detect_installations(product_keys: Iterable[str]) -> list[Path]:
    seen: set[str] = set()
    found: list[Path] = []
    product_keys = tuple(product_keys)
    for path in registry_install_locations(product_keys) + common_install_locations(product_keys):
        try:
            key = str(path.resolve()).lower()
        except OSError:
            key = str(path).lower()
        if key not in seen:
            seen.add(key)
            found.append(path)
    found.sort(key=lambda p: str(p).lower(), reverse=True)
    return found


def prompt_for_target(detected: list[Path]) -> Path:
    if detected:
        print("Detected supported Adobe installations:")
        for i, path in enumerate(detected, start=1):
            print(f"  {i}. {path}")
        answer = input("Choose a number, or enter an install folder/target file path: ").strip()
        if answer.isdigit():
            index = int(answer) - 1
            if 0 <= index < len(detected):
                return normalize_target_path(detected[index])
            raise PatchError("Selection out of range")
        if answer:
            return normalize_target_path(Path(answer))
    answer = input("Enter install folder, app exe, or target file path: ").strip()
    if not answer:
        raise PatchError("No target path provided")
    return normalize_target_path(Path(answer))


def resolve_target(args: argparse.Namespace) -> Path:
    if args.dll:
        return normalize_target_path(
            Path(args.dll),
            ("premiere", "media-encoder", "after-effects", "illustrator"),
        )
    if args.dictionary:
        dictionary = Path(args.dictionary).expanduser()
        if dictionary.is_file() and dictionary.name.lower() == AFTER_EFFECTS_DICTIONARY.lower():
            return dictionary
        raise PatchError(f"Could not find After Effects dictionary at: {dictionary}")
    if args.premiere_path:
        return normalize_target_path(Path(args.premiere_path), ("premiere",))
    if args.media_encoder_path:
        return normalize_target_path(Path(args.media_encoder_path), ("media-encoder",))
    if args.after_effects_path:
        return normalize_target_path(Path(args.after_effects_path), ("after-effects",))
    if args.illustrator_path:
        return normalize_target_path(Path(args.illustrator_path), ("illustrator",))

    product_keys = selected_product_keys(args.product)
    detected = detect_installations(product_keys)
    if args.list:
        for path in detected:
            print(path)
        raise SystemExit(0)

    if len(detected) == 1 and (args.yes or not sys.stdin.isatty()):
        return normalize_target_path(detected[0], product_keys)
    if detected and args.yes:
        return normalize_target_path(detected[0], product_keys)
    if sys.stdin.isatty():
        return prompt_for_target(detected)
    raise PatchError(
        "No supported Adobe installation detected. "
        "Use --premiere-path, --media-encoder-path, --after-effects-path, "
        "--illustrator-path, --dll, or --dictionary."
    )


def make_backup(target: Path, backup_dir: Optional[str]) -> Path:
    timestamp = _dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    backup_name = f"{target.name}.bak.no_simsun_{timestamp}"
    backup_path = (Path(backup_dir) if backup_dir else target.parent) / backup_name
    shutil.copy2(target, backup_path)
    return backup_path


def restore_backup(target: Path, backup: Path, dry_run: bool) -> None:
    if not backup.exists():
        raise PatchError(f"Backup does not exist: {backup}")
    if dry_run:
        print(f"Dry run: would restore {backup} -> {target} and delete the backup")
        return
    shutil.copy2(backup, target)
    backup.unlink()
    print(f"Restored {target} from {backup}")
    print(f"Deleted backup: {backup}")


# ---------------------------------------------------------------------------
# CLI orchestration

class AdobeNoSimSunApp:
    def __init__(self, args: argparse.Namespace) -> None:
        self.args = args

    def run(self) -> int:
        target = resolve_target(self.args)
        if self.args.restore:
            restore_backup(target, Path(self.args.restore), dry_run=self.args.dry_run)
            return 0

        font = validate_font_name(self.args.font).decode("ascii")
        self._guard_running_apps(target)
        self._warn_if_unelevated(target)

        original = target.read_bytes()
        result = self._patch_target(target, original, font)
        self._print_patch_log(target, result.log)
        return self._write_result(target, result)

    def _guard_running_apps(self, target: Path) -> None:
        running = running_products_for_target(target)
        if running and not self.args.ignore_running:
            raise PatchError(
                f"{', '.join(running)} appears to be running. "
                "Close it first, or use --ignore-running."
            )

    def _warn_if_unelevated(self, target: Path) -> None:
        if self.args.dry_run or os.name != "nt":
            return
        if "Program Files" not in str(target) or is_admin():
            return
        print("Warning: target is under Program Files and this process is not elevated.")
        print("If writing fails, re-run from an Administrator terminal.")

    def _patch_target(
        self,
        target: Path,
        original: bytes,
        font: str,
    ) -> PatchResult:
        target_name = target.name.lower()
        if target_name == TARGET_DLL.lower():
            if self.args.candidate_index is None:
                return patch_ui_framework(original, font)
            # Keep explicit legacy initializer selection available.
            return patch_image(original, font, candidate_index=self.args.candidate_index)
        if target_name == PREMIERE_EXE.lower():
            if self.args.candidate_index is not None:
                raise PatchError("--candidate-index does not apply to merged Premiere targets")
            return patch_premiere_exe(original, font)
        if target_name == ILLUSTRATOR_DVAAI.lower():
            if self.args.candidate_index is not None:
                raise PatchError("--candidate-index does not apply to Illustrator dvaai.dll targets")
            return patch_illustrator_dvaai(original, font)

        if target_name in PE_TARGET_NAMES:
            return patch_image(original, font, candidate_index=self.args.candidate_index)

        if target_name == AFTER_EFFECTS_DICTIONARY.lower():
            if self.args.candidate_index is not None:
                raise PatchError("--candidate-index only applies to PE targets")
            return patch_after_effects_dictionary(original, font)

        raise PatchError(
            f"Unsupported target file: {target.name}. "
            f"Expected {TARGET_DLL}, {AFTER_EFFECTS_DVAUI}, "
            f"{ILLUSTRATOR_DVAAI}, {ILLUSTRATOR_EXE}, or {AFTER_EFFECTS_DICTIONARY}."
        )

    def _print_patch_log(self, target: Path, log: list[str]) -> None:
        print(f"Target: {target}")
        print("\n".join(log))

    def _write_result(self, target: Path, result: PatchResult) -> int:
        if not result.changed:
            return 0
        if self.args.dry_run:
            print("Dry run: no files were changed.")
            return 0

        backup = make_backup(target, self.args.backup_dir) if result.backup_required else None
        target.write_bytes(result.data)
        if backup is not None:
            print(f"Backup: {backup}")
        else:
            print("Target is already patched; skipped creating a backup.")
        print("Patch applied successfully.")
        return 0


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "Patch Adobe Premiere Pro / Media Encoder / After Effects / Illustrator "
            "Chinese UI font away from SimSun."
        )
    )
    parser.add_argument("--font", default=DEFAULT_FONT, help=f"ASCII font family name. Default: {DEFAULT_FONT!r}")
    parser.add_argument("--premiere-path", help="Premiere install folder, Adobe Premiere Pro.exe, or UIFramework.dll path")
    parser.add_argument("--media-encoder-path", help="Media Encoder install folder, Adobe Media Encoder.exe, or UIFramework.dll path")
    parser.add_argument("--after-effects-path", help="After Effects install folder, Support Files folder, AfterFX.exe, or dvaui.dll path")
    parser.add_argument("--illustrator-path", help="Illustrator install folder, Contents\\Windows folder, or dvaai.dll path")
    parser.add_argument(
        "--product",
        choices=("all", "premiere", "media-encoder", "after-effects", "illustrator"),
        default="all",
        help="Product(s) to auto-detect when no explicit path is provided. Default: all",
    )
    parser.add_argument("--dll", help="Direct path to UIFramework.dll, merged Adobe Premiere Pro.exe, After Effects dvaui.dll, Illustrator dvaai.dll, or legacy Illustrator.exe")
    parser.add_argument("--dictionary", help="Deprecated: direct path to After Effects signed dictionary; only useful with --restore")
    parser.add_argument("--list", action="store_true", help="List detected supported install folders and exit")
    parser.add_argument("--dry-run", action="store_true", help="Analyze and print patch plan without writing")
    parser.add_argument("--yes", "-y", action="store_true", help="Do not prompt; choose the newest detected install")
    parser.add_argument("--ignore-running", action="store_true", help="Patch even if the target app appears to be running")
    parser.add_argument("--backup-dir", help="Directory for backup file; default is next to the target")
    parser.add_argument("--restore", help="Restore target file from the given backup path")
    parser.add_argument("--candidate-index", type=int, help="Use a specific candidate if multiple matches are found")
    return parser


def main(argv: Optional[list[str]] = None) -> int:
    args = build_arg_parser().parse_args(argv)
    try:
        return AdobeNoSimSunApp(args).run()
    except PatchError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 2
    except PermissionError as exc:
        print(f"Permission error: {exc}", file=sys.stderr)
        print("Try running this script from an Administrator terminal.", file=sys.stderr)
        return 3


if __name__ == "__main__":
    raise SystemExit(main())
