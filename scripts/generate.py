#!/usr/bin/env python3
"""Generate ANSI SIF 1.0, Cuis, and Squeak artifacts from canonical Tonel sources."""

from __future__ import annotations

import argparse
import difflib
import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


@dataclass
class MethodDef:
    is_class_side: bool
    category: str
    signature_and_body: str


@dataclass
class ClassDef:
    name: str
    superclass: str
    inst_vars: list[str]
    class_vars: list[str]
    category: str
    package: str
    comment: str
    methods: list[MethodDef]


def _skip_quoted(text: str, idx: int, quote: str) -> int:
    idx += 1
    n = len(text)
    while idx < n:
        if text[idx] == quote:
            if idx + 1 < n and text[idx + 1] == quote:
                idx += 2
            else:
                return idx + 1
        else:
            idx += 1
    raise ValueError(f"Unterminated {quote}-quoted literal")


def _parse_ston_list(body: str, key: str) -> list[str]:
    m = re.search(rf"#{re.escape(key)}\s*:\s*\[(.*?)\]", body, re.S)
    if not m:
        return []
    return re.findall(r"'([^']*)'", m.group(1))


def _parse_ston_str(body: str, key: str, default: str = "") -> str:
    m = re.search(rf"#{re.escape(key)}\s*:\s*'([^']*)'", body)
    return m.group(1) if m else default


def _dedent_tonel_body(raw_body: str) -> str:
    lines = raw_body.splitlines()
    while lines and not lines[0].strip():
        lines.pop(0)
    while lines and not lines[-1].strip():
        lines.pop()
    out: list[str] = []
    for line in lines:
        if line.startswith("\t"):
            out.append(line[1:])
        else:
            out.append(line)
    return "\n".join(out)


def parse_tonel_class(path: Path) -> ClassDef:
    text = path.read_text(encoding="utf-8")
    n = len(text)
    idx = 0

    def skip_ws(pos: int) -> int:
        while pos < n and text[pos].isspace():
            pos += 1
        return pos

    idx = skip_ws(idx)
    comment = ""
    if idx < n and text[idx] == '"':
        end = _skip_quoted(text, idx, '"')
        comment = text[idx + 1 : end - 1].replace('""', '"').strip()
        idx = skip_ws(end)

    if not text.startswith("Class", idx):
        raise ValueError(f"Expected Class declaration in {path}")
    brace_start = text.index("{", idx)
    depth = 1
    pos = brace_start + 1
    while pos < n and depth > 0:
        ch = text[pos]
        if ch == "'":
            pos = _skip_quoted(text, pos, "'")
        elif ch == "{":
            depth += 1
            pos += 1
        elif ch == "}":
            depth -= 1
            pos += 1
        else:
            pos += 1
    if depth != 0:
        raise ValueError(f"Unterminated Class metadata block in {path}")

    meta = text[brace_start + 1 : pos - 1]
    name = _parse_ston_str(meta, "name")
    superclass = _parse_ston_str(meta, "superclass")
    inst_vars = _parse_ston_list(meta, "instVars")
    class_vars = _parse_ston_list(meta, "classVars")
    category = _parse_ston_str(meta, "category", name)
    package = _parse_ston_str(meta, "package", category)

    methods: list[MethodDef] = []
    idx = skip_ws(pos)
    while idx < n:
        if text[idx] == "{":
            cat_end = text.index("}", idx)
            cat_meta = text[idx + 1 : cat_end]
            method_category = _parse_ston_str(cat_meta, "category", "as yet unclassified")
            idx = skip_ws(cat_end + 1)
        else:
            method_category = "as yet unclassified"

        header_match = re.match(
            rf"{re.escape(name)}(\s+class)?\s*>>\s*([^\[]+)\[",
            text[idx:],
        )
        if not header_match:
            raise ValueError(f"Expected method header near offset {idx} in {path}")
        is_class_side = header_match.group(1) is not None
        selector_part = header_match.group(2).strip()
        body_start = idx + header_match.end()

        depth = 1
        pos = body_start
        while pos < n and depth > 0:
            ch = text[pos]
            if ch == "$":
                pos += 2
            elif ch == "'":
                pos = _skip_quoted(text, pos, "'")
            elif ch == '"':
                pos = _skip_quoted(text, pos, '"')
            elif ch == "[":
                depth += 1
                pos += 1
            elif ch == "]":
                depth -= 1
                pos += 1
            else:
                pos += 1
        if depth != 0:
            raise ValueError(f"Unterminated method body for {selector_part} in {path}")

        body = _dedent_tonel_body(text[body_start : pos - 1])
        sig_and_body = f"{selector_part}\n{body}" if body else selector_part
        methods.append(
            MethodDef(
                is_class_side=is_class_side,
                category=method_category,
                signature_and_body=sig_and_body,
            )
        )
        idx = skip_ws(pos)

    return ClassDef(
        name=name,
        superclass=superclass,
        inst_vars=inst_vars,
        class_vars=class_vars,
        category=category,
        package=package,
        comment=comment,
        methods=methods,
    )


def escape_chunk(text: str) -> str:
    return text.replace("!", "!!")


def escape_st_string(text: str) -> str:
    return text.replace("'", "''")


def escape_st_comment(text: str) -> str:
    return text.replace('"', '""')


def ordered_methods(cls: ClassDef) -> list[MethodDef]:
    class_methods = [m for m in cls.methods if m.is_class_side]
    inst_methods = [m for m in cls.methods if not m.is_class_side]
    return class_methods + inst_methods


def indent_body(sig_and_body: str, indent: str = "\t") -> str:
    lines = sig_and_body.splitlines()
    header = lines[0]
    if len(lines) == 1:
        return header
    rest = [f"{indent}{line}" if line else "" for line in lines[1:]]
    return "\n".join([header, *rest])


def render_ansi(cls: ClassDef) -> str:
    chunks: list[str] = ["Smalltalk interchangeVersion: '1.0'!"]
    if cls.comment:
        chunks.append(f'"{escape_chunk(escape_st_comment(cls.comment))}"!')
    inst_str = " ".join(cls.inst_vars)
    class_str = " ".join(cls.class_vars)
    chunks.append(
        f"Class named: '{cls.name}' superclass: '{cls.superclass}' indexedInstanceVariables: #'none'\n"
        f"  instanceVariableNames: '{inst_str}' classVariableNames: '{class_str}' sharedPools: ''\n"
        f"  classInstanceVariableNames: ''!"
    )
    for m in ordered_methods(cls):
        side = "classMethod" if m.is_class_side else "method"
        chunks.append(f"{cls.name} {side}!")
        chunks.append(f"{escape_chunk(indent_body(m.signature_and_body, '  '))}!")
        chunks.append(f"Annotation key: 'category' value: '{escape_st_string(m.category)}'!")
    return "\n".join(chunks) + "\n"


def render_cuis(cls: ClassDef, package_name: str, requires: list[str], category_name: str) -> str:
    description = " ".join(cls.comment.split()) if cls.comment else package_name
    lines: list[str] = [
        "'From Cuis7.9 [latest update: #8149] on 1 January 2026 at 12:00:00 am'!",
        f"'Description {escape_st_string(description)}'!",
        f"!provides: '{package_name}' 1 0!",
    ]
    for req in requires:
        lines.append(f"!requires: '{req}' 1 0 nil!")
    cat_sym = f"#'{category_name}'" if "-" in category_name else f"#{category_name}"
    lines.extend(
        [
            f"SystemOrganization addCategory: {cat_sym}!",
            "",
            f"!classDefinition: #{cls.name} category: {cat_sym}!",
            f"{cls.superclass} subclass: #{cls.name}",
            f"\tinstanceVariableNames: '{' '.join(cls.inst_vars)}'",
            f"\tclassVariableNames: '{' '.join(cls.class_vars)}'",
            "\tpoolDictionaries: ''",
            f"\tcategory: '{category_name}'!",
            f"!classDefinition: '{cls.name} class' category: {cat_sym}!",
            f"{cls.name} class",
            "\tinstanceVariableNames: ''!",
        ]
    )
    if cls.comment:
        lines.extend(
            [
                "",
                f"!{cls.name} commentStamp: '<historical>' prior: 0!",
                f"{escape_chunk(cls.comment)}!",
            ]
        )
    for m in ordered_methods(cls):
        side = " class" if m.is_class_side else ""
        lines.append("")
        lines.append(f"!{cls.name}{side} methodsFor: '{escape_st_string(m.category)}' stamp: 'datastar-smalltalk'!")
        lines.append(f"{escape_chunk(indent_body(m.signature_and_body))}! !")
    return "\n".join(lines) + "\n"


def render_squeak(cls: ClassDef) -> str:
    lines: list[str] = [
        f"{cls.superclass} subclass: #{cls.name}",
        f"\tinstanceVariableNames: '{' '.join(cls.inst_vars)}'",
        f"\tclassVariableNames: '{' '.join(cls.class_vars)}'",
        "\tpoolDictionaries: ''",
        f"\tcategory: '{cls.category}'!",
    ]
    if cls.comment:
        lines.extend(
            [
                "",
                f"!{cls.name} commentStamp: '<historical>' prior: 0!",
                f"{escape_chunk(cls.comment)}!",
            ]
        )
    for m in ordered_methods(cls):
        side = " class" if m.is_class_side else ""
        lines.append("")
        lines.append(f"!{cls.name}{side} methodsFor: '{escape_st_string(m.category)}' stamp: 'datastar-smalltalk'!")
        lines.append(f"{escape_chunk(indent_body(m.signature_and_body))}! !")
    return "\n".join(lines) + "\n"


def build_outputs() -> dict[Path, str]:
    core = parse_tonel_class(ROOT / "src" / "Datastar" / "Datastar.class.st")
    tests = parse_tonel_class(ROOT / "src" / "Datastar-Tests" / "DatastarTest.class.st")
    return {
        ROOT / "ansi" / "Datastar.st": render_ansi(core),
        ROOT / "ansi" / "DatastarTests.st": render_ansi(tests),
        ROOT / "cuis" / "Datastar.pck.st": render_cuis(core, "Datastar", [], "Datastar"),
        ROOT / "cuis" / "DatastarTests.pck.st": render_cuis(
            tests, "DatastarTests", ["Datastar"], "DatastarTests"
        ),
        ROOT / "squeak" / "Datastar.st": render_squeak(core),
        ROOT / "squeak" / "DatastarTests.st": render_squeak(tests),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="Verify generated files are up to date without modifying them.",
    )
    args = parser.parse_args()

    outputs = build_outputs()
    if args.check:
        drifted = False
        for path, expected in outputs.items():
            if not path.exists():
                print(f"MISSING: {path.relative_to(ROOT)}", file=sys.stderr)
                drifted = True
                continue
            actual = path.read_text(encoding="utf-8")
            if actual != expected:
                print(f"DRIFTED: {path.relative_to(ROOT)}", file=sys.stderr)
                diff = difflib.unified_diff(
                    actual.splitlines(keepends=True),
                    expected.splitlines(keepends=True),
                    fromfile=str(path.relative_to(ROOT)),
                    tofile="generated",
                )
                sys.stderr.writelines(diff)
                drifted = True
        return 1 if drifted else 0

    for path, content in outputs.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
        print(f"wrote {path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
