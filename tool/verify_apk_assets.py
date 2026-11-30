"""Confirm that an existing Android APK contains the current offline assets."""

import argparse
from pathlib import Path
from zipfile import BadZipFile, ZipFile


REPO = Path(__file__).resolve().parent.parent
OFFLINE_ASSETS = (
    'assets/quiz_1500.json',
    'assets/translations/quiz_hi.json',
    'assets/translations/quiz_mr.json',
    'assets/video/home_loop.mp4',
    'assets/audio/correct.wav',
    'assets/audio/wrong.wav',
    'assets/fonts/Fredoka.ttf',
    'assets/fonts/Nunito.ttf',
    'assets/fonts/Baloo2.ttf',
    'assets/fonts/NotoSansDevanagari.ttf',
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk', type=Path)
    args = parser.parse_args()
    problems = []
    try:
        with ZipFile(args.apk) as apk:
            for asset in OFFLINE_ASSETS:
                try:
                    packaged = apk.read(f'assets/flutter_assets/{asset}')
                except KeyError:
                    problems.append(f'Missing from APK: {asset}')
                    continue
                if packaged != (REPO / asset).read_bytes():
                    problems.append(f'Differs from workspace: {asset}')
    except (OSError, BadZipFile) as error:
        parser.exit(1, f'{error}\n')
    if problems:
        parser.exit(1, '\n'.join(problems) + '\n')
    print(f'All {len(OFFLINE_ASSETS)} offline assets match the workspace.')


if __name__ == '__main__':
    main()
