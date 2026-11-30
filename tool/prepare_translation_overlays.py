"""Prepare generated quiz overlays while preserving answer-bearing literals."""

import argparse
import json
import re
import unicodedata
from pathlib import Path

MACHINE_ARTIFACT = re.compile(
    r'_BAR_|DTMF|\{\d+\}|KChar|Coptic|Ethiopian|@\s*(?:action|item)|SCSI|'
    r'Remote Control|%\s*1\b|dayname|monthname|watch tower', re.IGNORECASE
)
MEASUREMENT = re.compile(r'(\d+(?:\.\d+)?)\s*(cm|km|m|kg|g|ml|l|mm|litres?|minutes?|hours?)(\b)', re.IGNORECASE)

MEASUREMENT_LABELS = {
    'hi': dict(cm='सेमी', km='किमी', m='मीटर', kg='किलो', g='ग्राम', ml='मिली', l='लीटर', mm='मिमी', litre='लीटर', minute='मिनट', hour='घंटे'),
    'mr': dict(cm='सेमी', km='किमी', m='मीटर', kg='किलो', g='ग्रॅम', ml='मिली', l='लिटर', mm='मिमी', litre='लिटर', minute='मिनिटे', hour='तास'),
}


def measurement_label(option, language):
    matches = list(MEASUREMENT.finditer(option))
    if not matches or MEASUREMENT.sub('', option).strip():
        return None
    labels = MEASUREMENT_LABELS[language]
    return MEASUREMENT.sub(lambda m: f"{m[1]} {labels[m[2].lower().removesuffix('s')]}", option)


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def literal(text):
    return not any(char.isalpha() for char in text)


def canonical(text):
    return unicodedata.normalize("NFKC", text).strip().casefold()


def numbers(text):
    return [
        ''.join(str(unicodedata.decimal(digit)) for digit in token)
        for token in re.findall(r'\d+', text)
    ]


def preserve_numbers(original, translation):
    expected = numbers(original)
    if MACHINE_ARTIFACT.search(translation):
        return original
    if original.count('__') != translation.count('__'):
        return original
    if expected and expected != numbers(translation):
        return original
    return translation


def prepare(source, draft, glossary, language):
    prompt = preserve_numbers(source['question'], draft["question"].strip())
    hint = preserve_numbers(source['hint'], draft["hint"].strip())
    english_exercise = source["subject"] == "Language/English"
    if english_exercise and prompt != source["question"]:
        prompt = f"{prompt}\n\n{source['question']}"
    options = [
        original if english_exercise or literal(original) else (
            glossary.get(canonical(original)) or measurement_label(original, language)
            or preserve_numbers(original, translation.strip())
        )
        for original, translation in zip(source["options"], draft["options"], strict=True)
    ]
    if len({canonical(option) for option in options}) != len(options):
        # The original choices carry the distinction that the translation lost.
        options = source["options"]
    return {"question": prompt, "hint": hint, "options": options}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('languages', nargs='*', default=['hi', 'mr'])
    args = parser.parse_args()
    if any(language not in {'hi', 'mr'} for language in args.languages):
        parser.error('choose hi or mr')
    source = read(Path("assets/quiz_1500.json"))
    for language in args.languages:
        name = f"quiz_{language}.json"
        draft = read(Path("quiz_work/translation_drafts") / name)
        if set(draft) != {str(row["id"]) for row in source}:
            raise ValueError(f"Question IDs differ for {language}")
        glossary_path = Path('tool') / f'quiz_{language}_options.json'
        glossary = read(glossary_path) if glossary_path.exists() else {}
        overlay = {str(row["id"]): prepare(row, draft[str(row["id"])], glossary, language) for row in source}
        corrections = Path('tool') / f'quiz_{language}_corrections.json'
        if corrections.exists():
            for question_id, fields in read(corrections).items():
                overlay[question_id].update(fields)
        output = Path("assets/translations") / name
        output.write_text(json.dumps(overlay, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Prepared {len(overlay)} {language} entries")


if __name__ == "__main__":
    main()
